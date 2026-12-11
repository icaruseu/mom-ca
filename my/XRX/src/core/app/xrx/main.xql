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
along with VdU/VRET.  If not, see http://www.gnu.org/licenses/.

We expect VdU/VRET to be distributed in the future with a license more lenient towards the inclusion of components into other systems, once it leaves the active development stage.
:)

(: w3c namespaces :)
declare namespace xhtml="http://www.w3.org/1999/xhtml";
declare namespace exerr="http://www.exist-db.org/xqt-errors/";
declare namespace xf="http://www.w3.org/2002/xforms";
declare namespace ev="http://www.w3.org/2001/xml-events";
declare namespace xsl="http://www.w3.org/1999/XSL/Transform";
declare namespace xlink="http://www.w3.org/1999/xlink";
declare namespace xs="http://www.w3.org/2001/XMLSchema";
(: xforms processor specific namespaces :)
declare namespace bf="http://betterform.sourceforge.net/xforms";
declare namespace bfc="http://betterform.sourceforge.net/xforms/controls";
(: database specific namespaces :)
declare namespace file="http://exist-db.org/xquery/file";
declare namespace exist="http://exist.sourceforge.net/NS/exist";
(: XRX specific namespaces :)
declare namespace constructor="http://www.monasterium.net/NS/constructor";

#DECLARE_XRX_NAMESPACES

import module namespace kwic="http://exist-db.org/xquery/kwic";
import module namespace excel="http://exist-db.org/xquery/excel";
import module namespace datetime="http://exist-db.org/xquery/datetime";
import module namespace json="http://www.json.org";


#IMPORT_XRX_MODULES

declare default collation "?lang=de-DE"; 
declare option exist:serialize "indent=no";

(:
    ##################
    #
    # Internal Variables
    #
    ##################
:)

(: get the request data stream :)
declare variable $data :=
    request:get-data();

(:
    ##################
    #
    # Get cached resources
    #
    ##################
:)
declare function local:etag($path-to-binary-resource as xs:string, $last-modified as xs:dateTime, $domain-tag as xs:string) as xs:string {

    concat( $domain-tag, 
            '-', 
            util:document-id($path-to-binary-resource),
            '-', 
            translate(substring($last-modified, 1, 19), ':-T', '')
    )
};

declare function local:etag-from-uri($path-to-binary-resource as xs:string, $domain-tag as xs:string) as xs:string {

    local:etag( $path-to-binary-resource,
                xmldb:last-modified(util:collection-name($path-to-binary-resource), util:document-name($path-to-binary-resource)), 
                $domain-tag
    )
};
 
declare function local:http-date($date-time as xs:dateTime) as xs:string {
    format-dateTime(adjust-dateTime-to-timezone($date-time, xs:dayTimeDuration('PT0H')), '[FNn,*-3], [D01] [MNn,*-3] [Y0001] [H01]:[m01]:[s01] GMT', 'en', (), ())
};

declare function local:cached-resource( 
    $original-path as xs:string?,
    $path-to-binary-resource as xs:string,
    $expires-after as xs:dayTimeDuration?,
    $must-revalidate as xs:boolean,
    $do-not-cache as xs:string,
    $domain as xs:string?,
    $content
) {

    let $collection := util:collection-name($path-to-binary-resource)
    let $file := util:document-name($path-to-binary-resource)
    return
    if(string-length($path-to-binary-resource) = 0) then 
    (
        response:set-status-code(404),
        concat($original-path, ' ( ', $path-to-binary-resource, ' ) not found.')        
    ) 
    else 
    (
        let $last-modified := xmldb:last-modified($collection, $file)
        (: the ETag contains the modification time, so it alone decides about 304 :)
        let $etag := concat('"', local:etag($path-to-binary-resource, $last-modified, $domain), '"')
        let $none-match := for $tag in tokenize(request:get-header('If-None-Match'), ',') return replace(normalize-space($tag), '^W/', '')
        let $expire-after := if(empty($expires-after)) then xs:dayTimeDuration('P365D') else $expires-after
        return
        if(not($do-not-cache = 'true') and $etag = $none-match) 
        then
        (
            response:set-status-code(304),
            response:set-header("Cache-Control", concat('public, max-age=', $expire-after div xs:dayTimeDuration('PT1S'))),
            304
        )
        else 
        (
            let $max-age := $expire-after div xs:dayTimeDuration('PT1S')
            let $headers := 
            (
                response:set-header('ETag', $etag),
                response:set-header('Last-Modified', local:http-date($last-modified)),
                if($do-not-cache = 'true') then 
                (
                    response:set-header('Cache-Control', 'no-cache, no-store, max-age=0, must-revalidate'),
                    response:set-header('X-Content-Type-Options', 'nosniff')
                )
                else
                    response:set-header('Cache-Control', concat('public, max-age=', $max-age, if($must-revalidate) then ', must-revalidate' else ''))
            )
            return
            $content
        )
     )                                       
};

(:
    ##################
    #
    # Helper Functions
    #
    ##################
:)
declare function local:eval($xrx as element()) {

    let $serialize := util:serialize($xrx, ())
    (: a session created inside the evaluation stays invisible to the
       rest of it, so values stored there would read back empty :)
    let $session := if(contains($serialize, 'session:')) then session:create() else ()
    let $remember := request:set-attribute('xrx.evaluated-source', $serialize)
    return
    if($serialize != '') then util:eval($serialize, false())
    else()
};

(:
    ##################
    #
    # Main Functions
    #
    ##################
:)
(:
    Atom writes over HTTP come only from the editing widgets, so each
    feed gets the rule of the widget that writes it. Services call the
    atom module directly and are checked by their own rules.
:)
declare function local:atom-write-allowed($atom-action as xs:string) as xs:boolean {

    let $feed := xmldb:decode($atom:feed)
    let $tokens := tokenize($feed, '/')[. != '']
    let $feed-position := if($tokens[1] = 'xrx.htdoc' or starts-with($tokens[1], 'metadata.', 'http://www.w3.org/2005/xpath-functions/collation/codepoint')) then 1 else ()
    let $collection := $tokens[$feed-position]
    let $metadata-manager := <xrx:rule><xrx:user/><xrx:role>metadata-manager</xrx:role></xrx:rule>
    return
    if(tokenize($feed, '/') = ('.', '..') or empty($feed-position)) then false()
    else if($collection = 'xrx.htdoc') then
        $atom-action = ('PUT', 'POST') and auth:matches(<xrx:rule><xrx:user/><xrx:role>html-author</xrx:role></xrx:rule>)
    else if($collection = ('metadata.archive.public', 'metadata.fond.public')) then
        $atom-action = ('PUT', 'POST') and (
            auth:matches($metadata-manager)
            or auth:matches(<xrx:rule><xrx:user/><xrx:community>{ metadata:atomid('archive', $tokens[$feed-position + 1]) }</xrx:community></xrx:rule>)
        )
    else if($collection = 'metadata.collection.public') then
        $atom-action = 'PUT' and auth:matches($metadata-manager)
    else if($collection = 'metadata.charter.saved') then
        (: an existing saved charter: POST by the user who saved it, CONTRIBUTE also by someone who may publish it. The posted entry keeps the stored id, because a second entry with another charter's id would block that charter. :)
        let $saved-id := string(doc(concat($atom:db-base-uri, $atom:collection, $atom:resource))/atom:entry/atom:id)
        return
        $atom-action = ('POST', 'CONTRIBUTE') and $saved-id != ''
        and string(($data/descendant-or-self::atom:entry)[1]/atom:id) = $saved-id
        and auth:matches(<xrx:rule><xrx:user/><xrx:dbgroup>atom</xrx:dbgroup></xrx:rule>)
        and (publication:is-saved($xrx:user-xml, $saved-id) or ($atom-action = 'CONTRIBUTE' and publication:may-publish($saved-id)))
    else false()
};

(: main function to process atom requests :)
declare function local:mode-atom() {

    let $atom-action := $xrx:tokenized-uri[2]

    return

    if($atom-action = 'GET') then atom:GET()
    else if($atom-action = ('PUT', 'POST', 'DELETE', 'CONTRIBUTE') and not(local:atom-write-allowed($atom-action))) then
        response:set-status-code(403)
    else if($atom-action = 'PUT') then atom:PUT($data)
    else if($atom-action = 'POST') then atom:POST($data)
    else if($atom-action = 'CONTRIBUTE') then atom:CONTRIBUTE($data)
    else()
};

(: main function to process css requests :)
declare function local:mode-css() {
    
    let $atomid := request:get-parameter('atomid', '')
    let $compiled-css := collection($xrx:live-project-db-base-collection-path)/xhtml:style[@id=$atomid]
    let $cached-resource := 
        local:cached-resource(
            request:get-url(),
            concat(util:collection-name($compiled-css), '/', util:document-name($compiled-css)),
            xs:dayTimeDuration('P30D'),
            true(),
            request:get-parameter("doNotCache", ''),
            request:get-server-name(),
            $compiled-css
        )
    return
    typeswitch($cached-resource)
    case (xs:integer) return ()
    default return local:eval($cached-resource)
};

declare function local:mode-javascript() {

    let $atomid := request:get-parameter('atomid', '')
    let $compiled-javascript := collection($xrx:live-project-db-base-collection-path)/xhtml:script[@id=$atomid]
    let $cached-resource := 
        local:cached-resource(
            request:get-url(),
            concat(util:collection-name($compiled-javascript), '/', util:document-name($compiled-javascript)),
            xs:dayTimeDuration('P30D'),
            true(),
            request:get-parameter("doNotCache", ''),
            request:get-server-name(),
            $compiled-javascript
        )
    return
    typeswitch($cached-resource)
    case (xs:integer) return ()
    default return xs:string($cached-resource)
};

(: main function to process htdocs :)
declare function local:mode-htdoc() {

    let $mainwidgetid := widget:mainwidgetid($xrx:mainwidget/xrx:id/text())
    let $compiled-htdocwidget := collection($xrx:live-project-db-base-collection-path)/xhtml:html[@id=$mainwidgetid]
    let $xforms := request:set-attribute('betterform.filter.ignoreResponseBody', 'true')
    return
    local:eval($compiled-htdocwidget)

};

(: main function to process embedded widgets :)
declare function local:mode-embeddedwidget() {

    let $embeddedwidgetid := widget:embeddedwidgetid($xrx:embeddedwidget/xrx:id/text())
    let $compiled-embeddedwidget := collection($xrx:live-project-db-base-collection-path)/xhtml:div[@id=$embeddedwidgetid]
    let $xforms := 
        if($xrx:xformsflag) then 
            ()
        else
            request:set-attribute('betterform.filter.ignoreResponseBody', 'true')
    return
    local:eval($compiled-embeddedwidget)
};

(:
    The ETag of a public charter page for anonymous visitors: the last change
    of the charter, of its fond and archive or its collection, of the
    controlled vocabularies and of the compiled page, plus the language and
    the date. A cache can then keep the page and revalidate it with a lookup
    instead of a rendering. Publishing imported charters updates the fond's or
    collection's metadata, so the previous and next links follow at once.
    Translated interface texts aren't part of it, because checking the
    language catalogs would cost more than rendering, so a new translation
    reaches cached charter pages only on the next day.
:)
declare function local:charter-etag($compiled-mainwidget as element()) as xs:string? {

    let $tokens := $xrx:tokenized-uri
    let $path-tokens :=
        if(count($tokens) = 4 and $tokens[4] = 'charter') then subsequence($tokens, 1, 3)
        else if(count($tokens) = 3 and $tokens[3] = 'charter') then subsequence($tokens, 1, 2)
        else ()
    return
    if(empty($path-tokens) or $path-tokens = ('', '.', '..')) then ()
    else
        let $data := conf:param('data-db-base-uri')
        let $context-path := string-join($path-tokens[position() lt last()], '/')
        let $collection := concat($data, 'metadata.charter.public/', $context-path)
        let $resource := concat($path-tokens[last()], '.cei.xml')
        let $context-collections := (
            if(count($path-tokens) = 3) then (concat($data, 'metadata.fond.public/', $context-path), concat($data, 'metadata.archive.public/', $path-tokens[1]))
            else (concat($data, 'metadata.collection.public/', $context-path), concat($data, 'metadata.mycollection.public/', $context-path)),
            concat($data, 'metadata.controlledVocabulary.public')
        )
        return
        if(not(doc-available(concat($collection, '/', $resource)))) then ()
        else
            let $changes := (
                xmldb:last-modified($collection, $resource),
                for $context in $context-collections[xmldb:collection-available(.)]
                for $name in xmldb:get-child-resources($context)
                return xmldb:last-modified($context, $name),
                xmldb:last-modified(util:collection-name($compiled-mainwidget), util:document-name($compiled-mainwidget))
            )
            return
            concat('"charter-', string-join(for $change in $changes return translate(string($change), ':-T.+Z', ''), '-'), '-', $xrx:lang, '-', translate(string(current-date()), ':-+Z', ''), '"')
};

(: main function to process main widgets :)
declare function local:mode-mainwidget() {

    let $mainwidgetid := widget:mainwidgetid($xrx:mainwidget/xrx:id/text())
    let $compiled-mainwidget := collection($xrx:live-project-db-base-collection-path)/xhtml:html[@id=$mainwidgetid]
    let $etag :=
        if($xrx:mainwidget/xrx:id = 'tag:www.monasterium.net,2011:/mom/widget/charter' and xmldb:get-current-user() = 'guest' and not(session:exists())) then
            local:charter-etag($compiled-mainwidget)
        else ()
    let $none-match := for $tag in tokenize(request:get-header('If-None-Match'), ',') return replace(normalize-space($tag), '^W/', '')
    let $xforms := 
        if($xrx:xformsflag) then 
            ()
        else
            request:set-attribute('betterform.filter.ignoreResponseBody', 'true')
    return
    if(exists($etag) and $etag = $none-match) then
        response:set-status-code(304)
    else
    (
        if(exists($etag)) then
        (
            response:set-header('ETag', $etag),
            response:set-header('Cache-Control', 'no-cache'),
            response:set-header('Vary', 'Accept-Language')
        )
        else (),
        local:eval($compiled-mainwidget)
    )
};

(: main function to process services :)
declare function local:mode-service() {

    let $serviceid := $xrx:service/xrx:id/text()
    let $compiled-service := collection($xrx:live-project-db-base-collection-path)/xrx:service[@id=$serviceid]
    let $result := local:eval($compiled-service)/xrx:body/node()
    return
    if($xrx:translateflag and exists($result)) then
        i18n:translate-xml($result)
    else
        $result
};

declare function local:mode-resource() {

    let $resourceid := xs:string(request:get-parameter('atomid', ''))
    let $uri := resource:uri($resourceid, ($xrx:live-project-db-base-collection, $xrx:resource-db-base-collection))
    let $mime-type := resource:mime-type($uri)
    let $resource := resource:document($uri)
    let $name := resource:name($resourceid, ($xrx:live-project-db-base-collection, $xrx:resource-db-base-collection))
    let $serialize := util:declare-option('exist:serialize', concat('media-type=', $mime-type))
    let $cached-resource :=         
        local:cached-resource(
            request:get-url(),
            $uri,
            xs:dayTimeDuration('P30D'),
            true(),
            request:get-parameter("doNotCache", ''),
            request:get-server-name(),
            $resource
        )
    
    return
    typeswitch($cached-resource)
    case (xs:integer) return ()
    default return     
        if(util:binary-doc-available($uri)) then
            response:stream-binary(
                $cached-resource,
                $mime-type,
                $name
            )
        else $cached-resource
};

(:
    ##################
    #
    # Function Calls
    #
    ##################
:)
(:
    Function calls depending on the 
    XRX mode. This XQuery script (xrx.xql)
    only accepts incoming URIs of the
    following form
    
    /atom/?atomid=%SOME_ATOM_ID%
    /css/?atomid=%SOME_ATOM_ID%
    /htdoc/?atomid=%SOME_ATOM_ID%
    /embeddedwidget/?atomid=%SOME_ATOM_ID%
    /mainwidget/?atomid=%SOME_ATOM_ID%
    
    where %SOME_ATOM_ID% should follow the rules
    described in the Atom Syndication Format
    (http://www.ietf.org/rfc/rfc4287.txt)
    
    e.g.:
    tag:www.monasterium.net,2011:/mom/widget/tei2pdf 
:)
declare function local:main() {

    (: Apache ends a request after 90 s, so a longer query only keeps eXist
       busy for a visitor who is gone. Imports run on inside betterFORM
       after that and would be left half done, so they keep a longer limit. :)
    let $timeout := util:declare-option('exist:timeout',
        if($xrx:mode = 'service' and $xrx:service/xrx:init/xrx:processor/xrx:longrunning = 'true') then conf:param('long-running-timeout-in-ms')
        else conf:param('timeout-in-ms'))
    (: Only widgets carry forms. betterFORM would otherwise process other XML responses and create a session. :)
    let $no-forms :=
        if($xrx:mode = ('atom', 'css', 'javascript', 'service', 'resource')) then
            request:set-attribute('betterform.filter.ignoreResponseBody', 'true')
        else ()
    let $mode := 
    (: mode atom :)
    if($xrx:mode = 'atom') then
    
        (
            util:declare-option('exist:serialize', 'method=xml media-type=application/xml'),
            local:mode-atom()
        )

    (: mode css :)
    else if($xrx:mode = 'css') then
    
        (
            util:declare-option('exist:serialize', 'method=text media-type=text/css'),
            local:mode-css()
        )

    (: mode css :)
    else if($xrx:mode = 'javascript') then
    
        (
            util:declare-option('exist:serialize', 'method=text media-type=text/javascript'),
            local:mode-javascript()
        )
    
    (: mode htdoc :)
    else if($xrx:mode = 'htdoc') then
    
        (
            util:declare-option('exist:serialize', 'method=xhtml media-type=text/html indent=no'),
            local:mode-htdoc()
        )
    
    (: mode service :)
    else if($xrx:mode = 'service') then
    
        (
            util:declare-option('exist:serialize', $xrx:serializeas),
            local:mode-service()
        )
    
    (: mode embedded widget :)    
    else if($xrx:mode = 'embeddedwidget') then
    
        (
            util:declare-option('exist:serialize', 'method=xml media-type=application/xml'),
            local:mode-embeddedwidget()
        )
    
    (: mode main widget (XForms enabled or disabled) :)
    else if($xrx:mode = 'mainwidget') then

        if($xrx:xformsflag) then
        (
            util:declare-option('exist:serialize', 'method=xhtml media-type=text/html omit-xml-declaration=no indent=no'),
            local:mode-mainwidget()
        )
        else
        (
            util:declare-option('exist:serialize', 'method=html5 media-type=text/html indent=no'),
            local:mode-mainwidget()        
        )

    (: mode resource :)
    else if($xrx:mode = 'resource') then

        local:mode-resource()

    else if($xrx:mode = 'redirect') then
    (
        response:set-status-code(301),
        response:set-header('Location', $xrx:resolver/xrx:location/string())
    )

    else response:set-status-code(404)
    return $mode
};

(: 
    we resolve the incoming URI and
    call the xrx mode we found in the
    project's URI resolver
:)
(: eXist's REST servlet, which runs this query, would answer an uncaught
   error with its full message, and for an error inside util:eval that
   message contains the whole compiled page or service. The log leaves
   that source out, and the visitor gets a generic page. A query that ran
   into its timeout is stopped before the catch can run, so the visitor
   gets eXist's short message, and eXist logs the timeout itself. :)
try {
    local:main()
}
catch * {
    let $description := string($err:description)
    let $source := string(request:get-attribute('xrx.evaluated-source'))
    (: contains() and substring-after() with the source as pattern throw an
       ArrayIndexOutOfBoundsException in eXist 4.7 on some pages :)
    let $marker := 'Error while evaluating expression: '
    let $after := substring-after($description, $marker)
    let $cause :=
        if($source ne '' and substring($after, 1, string-length($source)) eq $source) then
            concat(substring-before($description, $marker), $marker, '(source omitted)', substring($after, string-length($source) + 1))
        else substring($description, 1, 2000)
    let $log := util:log('error', concat('Request ', request:get-uri(), ' failed: ', $err:code, ' at ', $err:module, ':', $err:line-number, ': ', $cause,
        ' | XQuery stack: ', string-join($exerr:xquery-stack-trace, ' < ')))
    let $status := response:set-status-code(500)
    (: CSS and resources may already have set a long cache lifetime :)
    let $no-cache := response:set-header('Cache-Control', 'no-store')
    let $serialize := util:declare-option('exist:serialize', 'method=html5 media-type=text/html')
    return
    <html xmlns="http://www.w3.org/1999/xhtml">
        <head><title>Error - Monasterium.net</title></head>
        <body>
            <h1>Error</h1>
            <p>The page could not be produced. Please try again later.</p>
        </body>
    </html>
}
