xquery version "3.0";
(:~
This is a component file of the VdU Software for a Virtual Research Environment for the handling of Medieval charters.

As the source code is available here, it is somewhere between an alpha- and a beta-release, may be changed without any consideration of backward compatibility of other parts of the system, therefore, without any notice.

This file is part of the VdU Virtual Research Environment Toolkit (VdU/VRET).

The VdU/VRET is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

VdU/VRET is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with VdU/VRET.  If not, see <http://www.gnu.org/licenses/>.

We expect VdU/VRET to be distributed in the future with a license more lenient towards the inclusion of components into other systems, once it leaves the active development stage.
:)



(:
    ##################
    #
    # Account Module
    #
    ##################
    
    
    A module that handles creating, updating or 
    removing a user account. This module was invented 
    in addition to the User Module to have all 
    security critical functions available at one
    place
    
    Since this module is included by xrx.xql
    these functions and variables are visible 
    for all widgets, services, portals ...
:)

module namespace account="http://www.monasterium.net/NS/account";

import module namespace conf="http://www.monasterium.net/NS/conf"
    at "../xrx/conf.xqm";
import module namespace atom="http://www.w3.org/2005/Atom"
    at "../data/atom.xqm";

declare namespace xrx="http://www.monasterium.net/NS/xrx";




(:
    ##################
    #
    # Variables
    #
    ##################
:)

(: all groups which should be set by default for a new user :)
declare variable $account:user-groups := ('guest', 'atom');
(: name of the DB admin user :)
declare variable $account:admin-user := 'admin';
(: password of the DB admin user :)
declare variable $account:admin-pass := conf:param('dba-password');




(:
    ##################
    #
    # Functions
    #
    ##################
:)

(: a copy of a user document without the password fields :)
declare function account:remove-password($node) {
    typeswitch($node)
    case document-node() return document { for $child in $node/node() return account:remove-password($child) }
    case element(xrx:password) return element { node-name($node) } { $node/@* }
    case element(xrx:username) return element { node-name($node) } { $node/@* }
    case element() return element { node-name($node) } { $node/@*, for $child in $node/node() return account:remove-password($child) }
    default return $node
};

(: 
    function returns true if the user 
    name handed over has a database account, false if not
:)
declare function account:is-known-user($email, $password) {
    
    xmldb:login(conf:param('xrx-user-db-base-uri'), $email, $password, false())
};

declare function account:exists-user($email as xs:string) as xs:boolean {
    system:as-user($account:admin-user, $account:admin-pass, xmldb:exists-user($email))
};

(: a user with a profile and an enabled database account :)
declare function account:is-active($email as xs:string) as xs:boolean {
    exists(collection(conf:param('xrx-user-db-base-uri'))/xrx:user[xrx:email = $email])
    and system:as-user($account:admin-user, $account:admin-pass, xmldb:exists-user($email) and sm:is-account-enabled($email))
};

declare function account:email-from-code($code as xs:string) as xs:string {
    let $email-binary := substring-before($code, ',')
    let $email := util:binary-to-string(xs:base64Binary($email-binary))
    return
    $email
};

(: a code for a link: the email address in base64 and a random token :)
declare function account:new-code($email as xs:string) as xs:string {
    concat(util:string-to-binary($email, 'UTF-8'), ',', util:uuid())
};

(: pending registrations, readable by dba accounts only, because their codes enable accounts :)
declare variable $account:registration-collection := concat(conf:param('data-db-base-uri'), 'xrx.registration');

(: an existing database account that only the website created: accounts of the database itself, such as admin and the dba accounts, have other groups :)
declare function account:is-website-account($email as xs:string) as xs:boolean {
    let $groups := system:as-user($account:admin-user, $account:admin-pass, sm:get-user-groups($email))
    return
    exists($groups) and (every $group in $groups satisfies $group = $account:user-groups)
};

(:
    Registers a user. The database account is created, or reset for an
    address whose profile was removed or never confirmed, and stays disabled
    until the code from the email confirms it, so the password is stored
    nowhere else. Returns the code, or nothing for an active user or a name
    that belongs to a database account the website didn't create.
:)
declare function account:register($user-xml) as xs:string? {
    let $email := string($user-xml//xrx:email[1])
    let $password := string($user-xml//xrx:password[1])
    return
    if ($email = '' or $password = '' or count($user-xml//xrx:email) ne 1 or not(contains($email, '@')) or account:is-active($email)
        or (account:exists-user($email) and not(account:is-website-account($email)))) then ()
    else
        let $code := account:new-code($email)
        let $registered := system:as-user($account:admin-user, $account:admin-pass, (
            if (xmldb:exists-user($email)) then xmldb:change-user($email, $password, $account:user-groups, '')
            else xmldb:create-user($email, $password, $account:user-groups, ''),
            sm:set-account-enabled($email, false()),
            if (xmldb:collection-available($account:registration-collection)) then ()
            else (
                xmldb:create-collection(conf:param('data-db-base-uri'), 'xrx.registration'),
                sm:chmod(xs:anyURI($account:registration-collection), 'rwx------')
            ),
            xmldb:store($account:registration-collection, concat(xmldb:encode($email), '.xml'),
                <xrx:registration email="{ $email }" code="{ substring-after($code, ',') }" expires="{ current-dateTime() + xs:dayTimeDuration('P1D') }"/>),
            sm:chmod(xs:anyURI(concat($account:registration-collection, '/', xmldb:encode($email), '.xml')), 'rw-------'),
            atom:POST(conf:param('xrx-user-atom-base-uri'), concat(xmldb:encode($email), '.xml'), account:remove-password($user-xml))
        ))
        return $code
};

(:
    Enables the account of a registration after its owner has clicked the
    link from the email. Returns the email address, or '' for an unknown,
    used or expired code.
:)
declare function account:confirm($code as xs:string) as xs:string {
    let $email := account:email-from-code($code)
    let $resource := concat(xmldb:encode($email), '.xml')
    return
    system:as-user($account:admin-user, $account:admin-pass,
        let $registration := doc(concat($account:registration-collection, '/', $resource))/xrx:registration
        return
        if (empty($registration) or $registration/@code ne substring-after($code, ',') or current-dateTime() gt xs:dateTime($registration/@expires)
            or empty(collection(conf:param('xrx-user-db-base-uri'))/xrx:user[xrx:email = $email]) or not(xmldb:exists-user($email))) then ''
        else (
            sm:set-account-enabled($email, true()),
            xmldb:remove($account:registration-collection, $resource),
            $email
        )
    )
};

(:
    A password reset code for an active user, with the random password it
    sets, kept in memory for an hour. Returns nothing for other addresses,
    so requests for unknown addresses store nothing.
:)
declare function account:reset-code($email as xs:string) as xs:string? {
    if (not(account:is-active($email))) then ()
    else
        let $code := account:new-code($email)
        let $create := if (cache:names() = 'passwordreset') then () else cache:create('passwordreset', map { 'maximumSize': 1000 })
        let $put := cache:put('passwordreset', $email, map {
            'code': substring-after($code, ','),
            'password': account:random-password(),
            'expires': current-dateTime() + xs:dayTimeDuration('PT1H')
        })
        return $code
};

(: the cache entry of a password reset code, if the code is valid :)
declare function account:reset-entry($code as xs:string) as map(*)? {
    let $email := account:email-from-code($code)
    let $entry := cache:get('passwordreset', $email)
    return
        if (empty($entry) or not($entry?code = substring-after($code, ',')) or current-dateTime() gt $entry?expires) then ()
        else $entry
};

(:
    function sets the new password from the
    reset code's cache entry after a user has
    clicked the 'new password link' sended by
    the account email service
:)
declare function account:reset-password($code) {
    let $email := account:email-from-code($code)
    let $entry := account:reset-entry($code)
    return
        if (empty($entry?password) or not(account:is-active($email))) then ()
        else (
            let $change-user :=
                system:as-user(
                    $account:admin-user,
                    $account:admin-pass,
                    xmldb:change-user($email, $entry?password, $account:user-groups, '')
                )
            let $remove-cache := cache:remove('passwordreset', $email)
            return
                $entry?password
        )
};

(: a random password for a reset :)
declare function account:random-password() as xs:string {
    substring(translate(util:uuid(), '-', ''), 1, 12)
};

(: the password a reset code sets :)
declare function account:new-password($code as xs:string) as xs:string? {
    account:reset-entry($code)?password
};

(: function updates the profile of the user handed over :)
declare function account:change-user-data($email as xs:string, $data) {
    if ($email = 'guest' or count($data//xrx:email) ne 1 or not($data//xrx:email = $email)) then ()
    else
    system:as-user(
        $account:admin-user,
        $account:admin-pass,
        atom:POST(conf:param('xrx-user-atom-base-uri'), concat(xmldb:encode($email), '.xml'), account:remove-password($data))
    )
};

(: function changes the password of a user :)
declare function account:change-password($email, $data) {
    let $oldpassword := $data//xrx:oldpassword/text()
    let $newpassword := $data//xrx:newpassword/text()
    let $auth := account:is-known-user($email, $oldpassword)
    let $change-password :=
        if($auth) then
            system:as-user(
                $account:admin-user,
                $account:admin-pass,
                xmldb:change-user($email, $newpassword, $account:user-groups, '')
            )
        else()
    return
    $auth
};

(: function removes a user account :)
declare function account:remove-user($email, $password) {
    let $auth := account:is-known-user($email, $password)
    let $remove-user-xml :=
        if($auth) then
            (: TODO: remove personal data like saved charters :)
            system:as-user(
                $account:admin-user,
                $account:admin-pass,
                xmldb:remove(conf:param('xrx-user-db-base-uri'), concat(xmldb:encode($email), '.xml'))
            )
            (: 
                The database account should never be removed
                otherwise backup and restore of XML resources
                doesnt work any more
            :)
        else()
    return
    $auth
};
