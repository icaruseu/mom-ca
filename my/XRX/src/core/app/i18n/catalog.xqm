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

module namespace catalog="http://www.monasterium.net/NS/catalog";

declare namespace xrx="http://www.monasterium.net/NS/xrx";

import module namespace conf="http://www.monasterium.net/NS/conf"
    at "../xrx/conf.xqm";
import module namespace atom="http://www.w3.org/2005/Atom"
    at "../data/atom.xqm";
import module namespace i18n="http://www.monasterium.net/NS/i18n"
    at "i18n.xqm";

declare variable $catalog:app-collection := collection($conf:db-base-collection-path);

declare variable $catalog:catalogs := conf:param('xrx-i18n-catalogs');

declare function catalog:update() {

    let $apps := $catalog:app-collection/xrx:app
    return
    <xrx:updated>
        <xrx:new>
            {
            for $app in $apps
            let $app-db-base-collection-path := util:collection-name($app)
            let $app-db-base-collection := collection($app-db-base-collection-path)
            let $appid := $app-db-base-collection/xrx:app/xrx:id/text()
            let $app-new-messages := catalog:new-messages($app-db-base-collection)
            let $catalog-name := catalog:name($appid)
            return
            <xrx:app path="{ $app-db-base-collection-path }">
                <xrx:new>{ catalog:update($catalog-name, $app-new-messages) }</xrx:new>
            </xrx:app>
            }
        </xrx:new>
    </xrx:updated>
};

declare function catalog:update($catalog-name as xs:string, $messages as element(xrx:i18n)*) {

    let $lang-keys := $i18n:languages/@key/string()
    return
    for $message in $messages
    let $message-key := string($message/xrx:key/text())
    return
        for $lang-key in $lang-keys
        let $feed := catalog:feed($lang-key, $catalog-name)
        let $entry-name := catalog:entry-name($message-key, $lang-key)
        let $new-entry := catalog:new-entry($lang-key, $message)
        (: catch unclean data: StMa 2020 :)
        let $post := try {
            atom:POST($feed, $entry-name, $new-entry)
        }   catch * {""}
        return
        <xrx:post>
          <xrx:feed>{ $feed }</xrx:feed>
          <xrx:entryname>{ $entry-name }</xrx:entryname>
          <xrx:entry>{ $post }</xrx:entry>
        </xrx:post>
};

declare function catalog:base-collection($lang-key as xs:string, $catalog-name as xs:string) {

    collection(catalog:base-collection-path($lang-key, $catalog-name))
};

declare function catalog:base-collection-path($lang-key as xs:string, $catalog-name as xs:string) as xs:string {

    concat(conf:param('xrx-i18n-db-base-uri'), $lang-key, '/app.', $catalog-name)
};

declare function catalog:feed($lang-key as xs:string, $catalog-name as xs:string) as xs:string {
    
    concat(conf:param('xrx-i18n-atom-base-uri'), $lang-key, '/app.', $catalog-name)
};

declare function catalog:entry-name($message-key as xs:string, $lang-key as xs:string) as xs:string {
    
    concat($message-key, '.', $lang-key, '.xml')
};

declare function catalog:new-entry($lang-key as xs:string, $message as element(xrx:i18n)) as element() {
    
    <atom:entry xmlns:atom="http://www.w3.org/2005/Atom">
        <atom:id/>
        <atom:title/>
        <atom:published/>
        <atom:updated/>
        <atom:author>
            <atom:email/>
        </atom:author>
        <app:control xmlns:app="http://www.w3.org/2007/app">
            <app:draft>no</app:draft>
        </app:control>
        <atom:content type="application/xml" xml:lang="{ $lang-key }">{ $message }</atom:content>
    </atom:entry>    
};

declare function catalog:new-messages($app-db-base-collection) as element()* {

    let $catalog-keys := distinct-values($i18n:db-base-collection//xrx:key)
    let $new-messages :=
        for $message in $app-db-base-collection//xrx:i18n
        let $key := xs:string($message/xrx:key/text())
        return
        (: a key with an enclosed expression is computed when the page is built :)
        if($key = '' or not($key) or contains($key, '{')) then ()
        else if($key = $catalog-keys) then ()
        else catalog:new-message($message)
    return
    catalog:distinct-messages($new-messages)
};

declare function catalog:new-message($app-message as element(xrx:i18n)) as element() {

    element { name($app-message/self::xrx:i18n) } {
    
        $app-message/@*,
        $app-message/*,
        <xrx:text/>
    }
};

declare function catalog:distinct-messages($messages as element(xrx:i18n)*) as element()* {

    let $distinct-keys := distinct-values($messages/xrx:key/text())
    for $key in $distinct-keys
    return
    ($messages[xrx:key=$key])[1]
};

declare function catalog:name($objectid as xs:string) as xs:string {

    let $default-catalog-name := $catalog:catalogs//xrx:catalog[@default='true']/@name/string()
    let $catalog-name := $catalog:catalogs//xrx:record[.=$objectid]/parent::xrx:catalog/@name/string()
    return
    ($catalog-name, $default-catalog-name)[1]
};

declare function catalog:add-language($language as xs:string) {

    let $default-lang := conf:param('default-lang')
    let $base-collection-path := concat(conf:param('xrx-i18n-db-base-uri'), $default-lang)
    let $base-collection := collection($base-collection-path)
    let $catalog-exists := xs:boolean($language = xmldb:get-child-collections(conf:param('xrx-i18n-db-base-uri')))
    return
    if(not($catalog-exists)) then
        <update>
        {
            for $entry in $base-collection/atom:entry
            let $uri := concat(util:collection-name($entry), '/', util:document-name($entry))
            let $catalog-name := substring-after(tokenize($uri, '/')[6], 'app.')
            let $new-message := catalog:new-message(
                <xrx:i18n>
                  <xrx:key>{ $entry//xrx:i18n/xrx:key/text() }</xrx:key>
                  <xrx:default>{ $entry//xrx:i18n/xrx:default/text() }</xrx:default>
                </xrx:i18n>
            )
            let $new-entry := catalog:new-entry($language, $new-message)
            let $feed := catalog:feed($language, $catalog-name)
            let $entry-name := replace(util:document-name($entry), 
                concat('.', $default-lang, '.xml'), concat('.', $language, '.xml'))
            let $post := atom:POST($feed, $entry-name, $new-entry)
            return
            <entry uri="{ $uri }" catalog-name="{ $catalog-name }" feed="{ $feed }" entry-name="{ $entry-name }"/>
        }
        </update>
    else <catalogExists/>
};
