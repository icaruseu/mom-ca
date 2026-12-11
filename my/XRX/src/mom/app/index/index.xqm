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


module namespace index="http://www.monasterium.net/NS/index";

import module namespace search="http://www.monasterium.net/NS/search"
      at "../search/search.xqm";
 
import module namespace kwic="http://exist-db.org/xquery/kwic";

import module namespace conf="http://www.monasterium.net/NS/conf" 
      at "../xrx/conf.xqm";

import module namespace charters="http://www.monasterium.net/NS/charters"
      at "../charters/charters.xqm";

declare namespace xmldb="http://exist-db.org/xquery/xmldb";
declare namespace xrx="http://www.monasterium.net/NS/xrx";
declare namespace cei="http://www.monasterium.net/NS/cei";
declare namespace tei="http://www.monasterium.net/NS/tei";
declare namespace skos="http://www.w3.org/2004/02/skos/core#";
declare namespace rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#";
declare namespace atom="http://www.w3.org/2005/Atom";

declare variable $index:personcollection := collection(concat(conf:param("data-db-base-uri"), "/metadata.person.public"));
declare variable $index:vocabularycollection := collection(concat(conf:param("data-db-base-uri"), "/metadata.controlledVocabulary.public"));
(: Sprachabkuerzel sind bisher in den Vokabularen nur 2stellig, deshalb $index:sprache :)
declare variable $index:sprache := substring($xrx:lang, 0,3);


(: function searches hits of a lemma in @ of published charters. 
and searches hits from narrower terms as well.
It returns the entries (atom:entry):
In the person index a specific value in the @key is searched
in other index a specific value in the @lemma is searched in the public collection
:)

declare function index:index-abfrage($term, $coll){
      let $all-hits :=
          if ($term = '') then ()
          else if ($coll = 'person') then index:register-charters()//cei:persName[@key = $term]/ancestor::cei:text[@type='charter']
          else (
            let $term-string := substring-after($term, '#')
            let $narrower-strings :=
                for $n in index:narrower($term)
                return substring-after($n, '#')
            return index:register-charters()//cei:index[@lemma = ($term-string, $narrower-strings)]/ancestor::cei:text[@type='charter']
                )
      for $hit in $all-hits
        let $date := charters:date-selector($hit/cei:body/cei:chDesc/cei:issued, 'from')
        order by number($date)
        return $hit/ancestor::atom:entry
};

(: Opening all public charters costs about 0.4 s per query, the
   collections with register markup a tenth of that. The list is
   recomputed daily like the home page statistics, so markup in a
   collection that had none shows up in the registers within a day. :)
declare function index:register-charters() as document-node()* {
    let $cached := cache:get('index', 'register-collections')
    let $paths :=
        if (exists($cached) and current-dateTime() - xs:dateTime($cached/@created) lt xs:dayTimeDuration('P1D')) then
            $cached/path/string()
        else
            let $all := collection(concat(conf:param("data-db-base-uri"), "/metadata.charter.public"))
            let $paths := distinct-values(for $node in ($all//cei:persName[@key] | $all//cei:index[@lemma]) return util:collection-name($node))
            let $put := cache:put('index', 'register-collections', <paths created="{ current-dateTime() }">{ for $path in $paths return <path>{ $path }</path> }</paths>)
            return $paths
    return
    if (empty($paths)) then () else collection($paths)
};

(: The hits and the register page are kept for paging through the hits
   one by one. A page without hits needs no session. :)
declare function index:remember-hits($hits as element(atom:entry)*) {
    if (exists($hits)) then
        (search:set-result($hits), session:set-attribute('whereami', request:get-uri()))
    else ()
};

declare function index:narrower($term as xs:string) as xs:string* {
  let $concepts := $index:vocabularycollection//skos:Concept
  let $uri := if (starts-with($term, '#')) then $term else concat('#', $term)
  let $voc := $concepts[@rdf:about = $uri]/skos:narrower
  return data($voc/@rdf:resource)
}; (: $narrow ist eine Sequenz an Strings, die auch gesucht werden sollen :)
 

(: the following two functions are needed to cut TEI data in order to get a userfriendly representation of the text in the UI :)
declare function index:if-absent
  ( $arg as item()* ,
    $value as item()* )  as item()* {

    if (exists($arg))
    then $arg
    else $value
 };
 
declare function index:replace-multi
  ( $arg as xs:string? ,
    $changeFrom as xs:string* ,
    $changeTo as xs:string* )  as xs:string? {

   if (count($changeFrom) > 0)
   then index:replace-multi(
          replace($arg, $changeFrom[1],
                     index:if-absent($changeTo[1],'')),
          $changeFrom[position() > 1],
          $changeTo[position() > 1])
   else $arg
 } ;

  
 (: function that reads terms from RDF :)
 declare function index:read-hierarchie($glossarlabel, $rdf, $voc){
     (: searching all concepts at every level would make the tree quadratic in the vocabulary size :)
     let $narrower := map:merge(
         for $concept in $glossarlabel//skos:Concept
         for $broader in distinct-values($concept/skos:broader/@rdf:resource)
         group by $broader
         return map:entry($broader, $concept)
     )
     return index:narrower-tree($narrower, $rdf, $voc)
 };

 declare function index:narrower-tree($narrower as map(*), $rdf as xs:string, $voc){
             for $g in $narrower($rdf)
                  let $newrdf := data($g/@rdf:about)
                  let $display-name := (if($g/skos:prefLabel/@xml:lang= $index:sprache) then $g/skos:prefLabel[@xml:lang= $index:sprache][1] else $g/skos:prefLabel[1])/string()
                  order by $display-name
                  let $newlabel := <a class="filter" href="{concat(conf:param('request-root'),'index/',$voc, '/',  replace($newrdf, '#', ''))}">{$display-name}</a>
            return  <div class="narrower">{$newlabel}<span>{index:narrower-tree($narrower, $newrdf, $voc)}</span></div>
            };
            
            
