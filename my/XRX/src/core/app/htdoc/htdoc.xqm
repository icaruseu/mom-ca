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

module namespace htdoc="http://www.monasterium.net/NS/htdoc";

declare namespace atom="http://www.w3.org/2005/Atom";
declare namespace xhtml="http://www.w3.org/1999/xhtml";

import module namespace conf="http://www.monasterium.net/NS/conf"
    at "../xrx/conf.xqm";
import module namespace i18n="http://www.monasterium.net/NS/i18n"
    at "../i18n/i18n.xqm";
import module namespace user="http://www.monasterium.net/NS/user"
    at "../user/user.xqm";
import module namespace xrx="http://www.monasterium.net/NS/xrx"
    at "../xrx/xrx.xqm";
    



(:
    ##################
    #
    # Htdoc System
    # (for handling static html pages)
    #
    ##################
    
    Since this module is included by xrx.xql
    these functions and variables are visible 
    for all widgets, services, portals ...
:)




(:
    ##################
    #
    # Variables
    #
    ##################
:)
(: DB base collection of all htdocs :)
declare variable $htdoc:db-base-collection-path :=
    conf:param('xrx-htdoc-db-base-uri');
(: DB base collection where all static htdocs are stored :)
declare variable $htdoc:db-base-collection :=
    collection(
        $htdoc:db-base-collection-path
    );
(: DB base collection for default htdocs :)
declare variable $htdoc:default-lang-db-base-collection := 
    collection(
        concat(
            $htdoc:db-base-collection-path,
            conf:param('default-lang')
        )
    );
(: 
    DB base collection for htdocs of 
    the currently selected language 
:)
declare variable $htdoc:actual-lang-db-base-collection := 
    collection(
        concat(
            $htdoc:db-base-collection-path,
            $xrx:lang
        )
    );


(:
    ##################
    #
    # Functions
    #
    ##################
:)
(: 
    returns a element of type atom:entry since
    all htdocs are treated as Atom entries.
    returns a empty sequence if no entry with the
    given Atom ID was found
:)       
declare function htdoc:get($atom-id as xs:string) as element()* {

    (
        $htdoc:actual-lang-db-base-collection//atom:id[.=$atom-id]/parent::atom:entry,
        $htdoc:default-lang-db-base-collection//atom:id[.=$atom-id]/parent::atom:entry
    )[1]
};

(:
    same as htdoc:get($atom-id as xs:string) but
    the language can be handed over to check 
    the existence of a specific htdoc
    entry
:)
declare function htdoc:get($atom-id as xs:string, $lang as xs:string) as element()* {

    collection(
        concat(
            $htdoc:db-base-collection-path,
            $lang
        )
    )//atom:id[.=$atom-id]/parent::atom:entry
};

(: 
    returns a element of type xhtml:div by 
    handing over a Atom entry
:)
declare function htdoc:process($htdoc-entry as element(atom:entry)*) as element()* {

    let $atom-content-element := $htdoc-entry//atom:content
    
    return
    
    if($htdoc-entry) then htdoc:html-fragment($atom-content-element/text())
	else ()
};

(:
    returns an xhtml:div with the content of the HTML in $html. Only the
    body's content goes into the page: util:parse-html returns a whole
    document, and a nested html element makes betterFORM render the page
    a second time.
:)
declare function htdoc:html-fragment($html as xs:string*) as element() {
    element { QName('http://www.w3.org/1999/xhtml', 'div') } {
        for $node in util:parse-html(concat('<div>', string-join($html, ''), '</div>'))//BODY/child::node()
        return htdoc:clean($node)
    }
};

(:
    Collection owners and metadata managers write the HTML of prefaces, and
    every visitor gets it. So it keeps only elements and attributes that
    can't run scripts, and links only to http, https, mailto or relative
    addresses. Images may also be data URLs, which an img element doesn't
    run. Another element gives way to its content, but scripts, styles,
    embedded objects and the like go with theirs.
:)
declare variable $htdoc:elements := ('a', 'address', 'b', 'blockquote', 'br', 'caption', 'div', 'em', 'font', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'hr', 'i', 'img', 'input', 'li', 'ol', 'p', 's', 'span', 'strike', 'strong', 'sub', 'sup', 'table', 'tbody', 'td', 'tfoot', 'th', 'thead', 'tr', 'u', 'ul');
declare variable $htdoc:elements-without-text := ('applet', 'base', 'embed', 'frame', 'frameset', 'head', 'iframe', 'link', 'math', 'meta', 'noscript', 'object', 'script', 'style', 'svg', 'template');
declare variable $htdoc:attributes := ('action', 'align', 'alt', 'border', 'cellpadding', 'cellspacing', 'class', 'color', 'colspan', 'face', 'height', 'href', 'id', 'lang', 'method', 'name', 'rowspan', 'size', 'src', 'style', 'target', 'title', 'type', 'valign', 'value', 'width');
declare variable $htdoc:url-attributes := ('action', 'href', 'src');

declare function htdoc:clean($node as node()) as node()* {

    typeswitch($node)
    case element() return
        let $name := lower-case(local-name($node))
        return
        if($name = $htdoc:elements) then
            element { QName('http://www.w3.org/1999/xhtml', $name) } {
                for $attribute-name in distinct-values($node/@*/lower-case(local-name(.)))[. = $htdoc:attributes]
                let $value := string($node/@*[lower-case(local-name(.)) = $attribute-name][1])
                where not($attribute-name = $htdoc:url-attributes) or htdoc:safe-url($value, $attribute-name)
                return attribute { $attribute-name } { $value },
                for $child in $node/node() return htdoc:clean($child)
            }
        else if($name = $htdoc:elements-without-text) then ()
        else for $child in $node/node() return htdoc:clean($child)
    case text() return $node
    default return ()
};

(: Browsers ignore whitespace and control characters in a URL's scheme. :)
declare function htdoc:safe-url($url as xs:string, $attribute-name as xs:string) as xs:boolean {

    let $compact := lower-case(replace($url, '[\s\p{Cc}]', ''))
    return
    not(matches($compact, '^[^/?#]*:'))
    or matches($compact, '^(https?|mailto):')
    or ($attribute-name = 'src' and starts-with($compact, 'data:image/'))
};

declare function htdoc:id($htdoc-entry as element(atom:entry)) as xs:string* {

    $htdoc-entry/atom:id/text()
};

(:
    returns the Atom title of a htdoc entry
:)
declare function htdoc:title($htdoc-entry as element(atom:entry)*) as element()* {

    <xhtml:span>{ i18n:translate($htdoc-entry/atom:title/xrx:i18n) }</xhtml:span>
};

(:
    returns the name of the author in 
    a readable form (firstname name)
    by handing over a atom:entry element
:)
declare function htdoc:author($htdoc-entry as element(atom:entry)) as xs:string* {
    
    let $user-id := $htdoc-entry/atom:author/atom:email/text()
    return
    user:firstname-name($user-id)
};

declare function htdoc:updated($htdoc-entry as element(atom:entry)) as xs:string* {

    substring-before($htdoc-entry/atom:updated/text(), 'T')
};
