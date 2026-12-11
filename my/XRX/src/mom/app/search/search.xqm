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

module namespace search="http://www.monasterium.net/NS/search";

import module namespace xrx="http://www.monasterium.net/NS/xrx"
    at "../xrx/xrx.xqm";
import module namespace conf="http://www.monasterium.net/NS/conf"
    at "../xrx/conf.xqm";
import module namespace i18n="http://www.monasterium.net/NS/i18n"
    at "../i18n/i18n.xqm";
import module namespace charter="http://www.monasterium.net/NS/charter"
    at "../charter/charter.xqm";

declare namespace atom="http://www.w3.org/2005/Atom";
declare namespace cei="http://www.monasterium.net/NS/cei";
declare namespace tei="http://www.tei-c.org/ns/1.0";

(: request parameters :)
declare variable $search:q := translate(request:get-parameter('q', ''), "'", '?');
declare variable $search:img := request:get-parameter('img', '');
declare variable $search:annotations := request:get-parameter('annotations', '');
declare variable $search:sort := request:get-parameter('sort', 'date');
declare variable $search:p := request:get-parameter('p', 'results');
declare variable $search:from := request:get-parameter('from', '');
declare variable $search:to := request:get-parameter('to', '');
declare variable $search:arch-id := request:get-parameter('arch', '');
declare variable $search:fond-id := request:get-parameter('col', '');
declare variable $search:context := request:get-parameter('context', '');
declare variable $search:categories := request:get-parameter('categories', '');
declare variable $search:issued-place := request:get-parameter('issuedplace','');

declare variable $search:filter := ($search:q, $search:img, $search:annotations, $search:arch-id, $search:from, $search:to);

declare variable $search:options :=
    <options xmlns="">
        <default-operator>and</default-operator>
        <phrase-slop>0</phrase-slop>
        <leading-wildcard>no</leading-wildcard>
        <filter-rewrite>yes</filter-rewrite>
    </options>;



(: session parameters :)
declare variable $search:RESULT := 'result';
declare variable $search:CATEGORIES := 'categories';
declare variable $search:CATEGORIES_FILTERED := 'categories-filtered';
declare variable $search:CONTEXT := 'archives';
declare variable $search:CONTEXT_FILTERED := 'archives-filtered';
declare variable $search:HITS := 'hits';
declare variable $search:HITS_FILTERED := 'hits-filtered';
declare variable $search:QUERY := 'query';
declare variable $search:QUERY_TERM := 'searchterm';

declare variable $search:ATTRIBUTES := ($search:RESULT, $search:CATEGORIES,
    $search:CATEGORIES_FILTERED, $search:CONTEXT, $search:CONTEXT_FILTERED,
    $search:HITS, $search:HITS_FILTERED, $search:QUERY, $search:QUERY_TERM);



declare function search:categories() {

    if($search:categories = '') then search:all-categories()
    else search:categories-included()
};


(:~
  All possible categories configured in the database index.
:)
declare function search:all-categories() { 
   ('cei:abstract', 'cei:altIdentifier', 'cei:apprecatio', 'cei:arch', 'cei:archFond', 'cei:archIdentifier',
    'cei:arenga', 'cei:auth', 'cei:class', 'cei:condition', 'cei:corroboratio', 'cei:country', 'cei:datatio',
    'cei:date', 'cei:dateRange', 'cei:dimensions', 'cei:dispositio', 'cei:divNotes', 'cei:figDesc', 'cei:geogName',
    'cei:idno', 'cei:index', 'cei:inscriptio', 'cei:intitulatio', 'cei:invocatio', 'cei:issuer', 'cei:lang_MOM',
    'cei:legend', 'cei:listBibl', 'cei:listBiblEdition', 'cei:listBiblErw', 'cei:listBiblFaksimile',
    'cei:listBiblRegest', 'cei:material', 'cei:msIdentifier', 'cei:narratio', 'cei:nota', 'cei:notariusDesc',
    'cei:notariusSign', 'cei:notariusSub', 'cei:note', 'cei:persName', 'cei:physicalDesc', 'cei:placeName',
    'cei:publicatio', 'cei:quoteOriginaldatierung', 'cei:recipient', 'cei:region', 'cei:sanctio', 'cei:seal',
    'cei:sealCondition', 'cei:sealDesc', 'cei:sealDimensions', 'cei:sealMaterial', 'cei:setPhrase',
    'cei:settlement', 'cei:sigillant', 'cei:sourceDescRegest', 'cei:sourceDescVolltext', 'cei:subscriptio',
    'cei:tenor', 'cei:testis', 'cei:traditioForm', 'cei:witListPar', 'cei:witnessOrig',
    '@abbr', '@class', '@corr', '@expan', '@from', '@function', '@hand', '@key', '@lemma', '@reason',
    '@reg', '@sublemma', '@sic', '@to', '@value', 'tei:span') 
};



(:~
  Categories currently selected by the user.
:)
(: only known categories, because each becomes a path step of an evaluated query :)
declare function search:categories-included() {
    let $categories :=
        if ($search:categories !='') then
        tokenize(xmldb:decode($search:categories), ',')
        else (for $cat in session:get-attribute($search:CATEGORIES)//@key/string()
         return $cat)
    return
    $categories[. = (search:all-categories(), 'cei:text')]
};



(:~
  Categories currently deselected by the user
:)
declare function search:categories-excluded() {
    
    let $included := search:categories-included()
    for $cat in session:get-attribute($search:CATEGORIES)//@key/string()
    
    return
    if($cat = $included) then ()
    else $cat
};



(:~
  Context (collection/fond) currently selected by the user.
:)
declare function search:context() {

    let $tok := tokenize(xmldb:decode($search:context), ',') 
    return
    if($search:context = '') then
        ()
    else if(empty($tok)) then
        xmldb:encode($search:context)
    else 
        for $t in $tok
        let $arch := contains($t, ';')       
        return
        if($arch) then replace(xmldb:encode(replace($t, ';', '____')), '____', ';')
        else xmldb:encode($t) 
};


declare function search:query-string-scope($metadata-charter-db-base-collection-path) as xs:string {
    
    (: do we search inside selected fonds or collections? :)
    if($search:context != '') then
        let $contexts := 
            for $ctx in search:context()
            return
            concat("'", $metadata-charter-db-base-collection-path, replace($ctx, ';', '/'), "'")
        return
        concat('let $context := collection(', string-join($contexts, ','), ') ')
            
    (: a global search? :)
    else 
    concat('let $context := collection("', $metadata-charter-db-base-collection-path, '") ')
    
};



(: the basic full text query string :)
declare function search:term-query-string() as xs:string {

    concat("$context//cei:text[ft:query(./descendant-or-self::node(),'", $search:q, "',$search:options)]")
};



(: only hits with images? :)
declare function search:img-query-string() {

    if($search:img = 'true') then '[.//cei:graphic/@url]'
    else ''
    
};

(: only hits with annotations? :)
declare function search:anno-query-string() {

    if($search:annotations = 'true') then "[.//@facs]"
    else ''
    
};

(: sort by date or by internal ranking? :)
declare function search:sort-query-string() {

    if($search:sort = 'date') then
    ' order by (number($charter//cei:issued/(cei:date/@value[.!=""]|cei:dateRange/@to)[1]), number($charter//cei:issued/cei:dateRange[1]/@from))[1] ascending '
    else
    ' order by ft:score($charter) descending '    
};



(: compose the query string to be evaluated :)
declare function search:query-string($metadata-charter-db-base-collection-path) as xs:string {

    concat(search:query-string-scope($metadata-charter-db-base-collection-path),
        'for $charter in ',
        search:term-query-string(),
        search:img-query-string(),
        search:anno-query-string(),
        if(search:is-first-action()) then search:sort-query-string() else '',
        ' return $charter'
    )

};



declare function search:i18n-category-name($category) {

    if ($category != 'cei:text') then
        i18n:value(replace($category, ':', '_'), $xrx:lang, $category)
    else
        i18n:value('charter', $xrx:lang, 'charter')
};



declare function search:compile-categories-map($result) {

    map:new(
        for $category in search:categories()
        let $query-string := concat("$result/root()//", $category, "[ft:query(., '", $search:q, "', $search:options)]", 
                              if($search:annotations = 'true') then "[@facs or ./descendant::node()/@facs]" else())
        let $r := util:eval($query-string)
        let $count := count($r)       
        return
        if($count gt 0) then map:entry($category, $r) else ()
    )    
};

declare function search:compile-categories-xml($map) {
    
    let $categories :=
        <categories xmlns="">
            {
            for $key in map:keys($map)
            let $count := count(map:get($map, $key))
            return
            <category key="{ $key }" name="{ search:i18n-category-name($key) }" count="{ $count }"/>
            }
        </categories>
    return $categories
};

declare function search:compile-context($result) {

    let $tag-name := conf:param('atom-tag-name')
    let $context :=
        <context xmlns="">
            {
            for $charters in $result
            let $atomid := root($charters[1])/atom:entry/atom:id/text()
            let $ctx := charter:context($atomid, $tag-name)
            let $archid := charter:archid($atomid, $tag-name)
            let $key := 
                if($ctx = 'fond') then concat($archid, ';', charter:fondid($atomid, $tag-name))
                else charter:collectionid($atomid, $tag-name)
            group by $key
            order by $key
            return
            if($ctx = 'fond') then 
                <fond key="{ $archid }" name="{ $key }" count="{ count($charters) }"/>
            else
                <collection key="{ $key }" name="{ $key }" count="{ count($charters) }"/>
            }
        </context>

    return $context
};






declare function search:clear-session() {

    if(session:exists()) then
        for $attr in $search:ATTRIBUTES
        return
        session:remove-attribute($attr)
    else ()
};



declare function search:is-first-action() {
    $search:categories = '' and $search:context = ''
        and $search:img = '' and $search:q != ''
        and $search:annotations = '' and $search:issued-place = ''
};



declare function search:is-browse-action($query-string) {
    xs:string(session:get-attribute($search:QUERY)) = $query-string || string-join(search:categories-included(), '') 
};



declare function search:is-filter-action() {
    $search:categories != '' or $search:context != '' or $search:img != '' or $search:annotations != '' or $search:issued-place != ''
};


declare function search:set-categories($map) {

    let $categories := search:compile-categories-xml($map)
    let $set := session:set-attribute($search:CATEGORIES, $categories)

    return $categories
};



declare function search:set-categories-filtered($map, $categories) {

    let $cat := 
        if(empty($categories//*:category)) then 
            search:compile-categories-xml($map)
        else
            $categories
    let $set := session:set-attribute($search:CATEGORIES_FILTERED, $cat)
    return $cat
};



declare function search:set-context($result) {
    let $context := search:compile-context($result)
    
    let $set := session:set-attribute($search:CONTEXT, $context)
    return $context
};



declare function search:set-context-filtered($result, $context) {

    let $ctx := search:compile-context($result)
     
   
    let $set := session:set-attribute($search:CONTEXT_FILTERED, $ctx)


    return ()
};


declare function search:set-query($string) {

    let $set := session:set-attribute($search:QUERY, $string || string-join(search:categories-included(), ''))
    return ()
};



declare function search:set-result($result) {

    let $set := session:set-attribute($search:RESULT, $result)
    return ()
};



declare function search:set-hits($result-unique) {

    let $count := count($result-unique)
    let $set := session:set-attribute($search:HITS, 
        <hits xmlns="">
            <count>{ $count }</count>
        </hits>
    )
    return $count
};



declare function search:set-hits-filtered($result-unique, $count) {

    let $c := 
        if(empty($count)) then
            count($result-unique)
        else 
            $count
    let $set := session:set-attribute($search:HITS_FILTERED, 
        <hits xmlns="">
            <count>{ $c }</count>
        </hits>
    )
    return ()
};



declare function search:filter-result($result, $map) {
    
    (: just work with excluded categories when they are provided
    ~ otherwise just return ordered charters
    ~ search:categories-excluded gets all categories, which arent selected by the user.
    ~ By except/intersect those categories are filtered out of the resultset.
    :)
    let $excl := search:categories-excluded()
    let $return := 
        if(count($excl) > 0) then
            for $charter in ($result except
                (for $ex in $excl
                return 
                    map:get($map, $ex)/ancestor::cei:text)) intersect
                    ((for $in in search:categories-included()
                    return
                        map:get($map, $in)/ancestor::cei:text))
            order by 
                if($search:sort = 'date') then
                     ($charter//cei:date/@value, $charter//cei:dateRange/@from, $charter//cei:dateRange/@to)[1]
                else
                    ft:score($charter)
            return
            $charter
         else 
             for $charter in $result
                order by 
                    if($search:sort = 'date') then
                         ($charter//cei:date/@value, $charter//cei:dateRange/@from, $charter//cei:dateRange/@to)[1]
                    else
                        ft:score($charter)
                    return
                    $charter
    return $return
};


declare function search:search-issued-place($result){
    let $placeresults :=
        for $charter in $result
        return if($charter//cei:issued/cei:placeName[text()=$search:issued-place]) then $charter
        else ()
return $placeresults

};

(: The evaluated search, shared by all visitors for ten minutes, so that a
   client without a session, such as a crawler, does not rerun the whole
   search for every page of a result list. The entry count is small because
   a broad search holds many nodes. eXist's cache renews an entry's lifetime
   on every read, so the entry carries its own computation time. :)
declare function search:cached($key as xs:string, $compute as function() as map(*)) as map(*) {
    let $create := cache:create('search', map { 'maximumSize': 20, 'expireAfterAccess': 600000 })
    let $cached := cache:get('search', $key)
    return
    if(exists($cached) and search:readable($cached) and $cached('computed') gt current-dateTime() - xs:dayTimeDuration('PT10M')) then $cached
    else
        let $computed := map:merge(($compute(), map { 'computed': current-dateTime() }))
        let $put := cache:put('search', $key, $computed)
        return $computed
};

(: Cached values stay tied to the query that computed them. If that query
   ended with an error after storing them, reading them raises an error,
   so such an entry is computed again. :)
declare function search:readable($value) as xs:boolean {
    try {
        every $item in $value satisfies
            if($item instance of map(*)) then every $key in map:keys($item) satisfies search:readable($item($key))
            else true()
    }
    catch * { false() }
};

(: search:eval2 is called in the widget, the query-string is a full text search in metadata.charter.public in general or
   filtered collections or archives. 
   access to search results: search: is first-action() is the case when the users uses the input form
                             search:is-filter-action() is the case when filters are active
  :)

(: Lucene refuses an empty query and a wildcard at the start of a term, which
   the search hints rule out, so such a search finds nothing instead of
   failing. Inside quotation marks Lucene reads * and ? literally. :)
declare function search:is-refused-by-lucene($q as xs:string) as xs:boolean {
    normalize-space($q) = ''
    or matches(replace($q, '"[^"]*"', ''), '(^|[\s(+\-])[*?]')
};

declare function search:eval2($query-string) {
    if(search:is-browse-action($query-string)) then ()

    else if(search:is-refused-by-lucene($search:q)) then
        let $do := search:set-result(())
        let $count := search:set-hits(())
        return ()

    else if(search:is-first-action()) then
        let $set := session:set-attribute($search:QUERY_TERM, $search:q)
        (: $search:QUERY_TERM is used to remember if the users called the search:is-first-action() :)
        let $search := search:cached(concat('first ', $xrx:lang, ' ', $query-string), function() {
            let $result := util:eval($query-string)
            let $map := search:compile-categories-map($result)
            return map {
                'result': $result,
                'categories': search:compile-categories-xml($map),
                'context': search:compile-context($result)
            }
        })
        let $result := $search('result')

        (: the categories with their hit counts, unfiltered and filtered alike in a first action :)
        let $do := session:set-attribute($search:CATEGORIES, $search('categories'))
        let $do := session:set-attribute($search:CATEGORIES_FILTERED, $search('categories'))
        (: the collections and fonds with hits, unfiltered and filtered alike in a first action :)
        let $do := session:set-attribute($search:CONTEXT, $search('context'))
        let $do := session:set-attribute($search:CONTEXT_FILTERED, $search('context'))
        (: in the follwing further session vars are set to remember the results:)
        let $do := search:set-query($query-string)
        
        let $do := search:set-result($result)
        
        let $count := search:set-hits($result)
        
        let $do := search:set-hits-filtered($result, $count)
           
        return ()

    else if(search:is-filter-action()) then
        (: which categories filter-result excludes depends on the session, so only the evaluation is shared :)
        let $search := search:cached(concat('filter ', string-join(search:categories(), ','), ' ', $search:issued-place, ' ', $query-string), function() {
            let $result := util:eval($query-string)
            let $result := if($search:issued-place != "") then
                search:search-issued-place($result)
                else($result)
            return map {
                'result': $result,
                'map': search:compile-categories-map($result)
            }
        })
        let $result := $search('result')
        let $map := $search('map')
        (: $do does the following: if the user did search:is-first-action() before, then $searchQ (the searchterm in a session var)
         is supposed to be equal to the get-parameter 'q' and the filtered categories are set again,
         if the user copies a query URL or is linked from the archive or collection widget
          then the categories are set for the first time, the user has no search history          
         it is the same with the contexts  :)
       let $do := if(session:get-attribute($search:QUERY_TERM) = $search:q) then search:set-categories-filtered($map, ())
       else(let $do := search:set-categories($map)
             let $do := search:set-categories-filtered($map, 
                  session:get-attribute($search:CATEGORIES))
              return ())




        let $result := search:filter-result($result, $map)     

        let $do := if(session:get-attribute($search:QUERY_TERM) = $search:q) then search:set-context-filtered($result, ())
        else(let $do := search:set-context($result)
             let $do := search:set-context-filtered($result, 
                session:get-attribute($search:CONTEXT))
                return ())




        let $do := search:set-query($query-string)
                
        let $get := session:get-attribute($search:HITS)

        let $count := if(empty($get)) then search:set-hits($result) else()
 
        let $do := search:set-result($result)
        
        let $do := search:set-hits-filtered($result, ())


        return ()
        
    else
        search:clear-session()

};



declare function search:eval($query-string) {

    let $session-query-string := xs:string(session:get-attribute('querystring'))
    let $session-result := session:get-attribute('result')
    let $query-exists := 
        if($search:q != '') then true()
        else false()
    let $result-exists := 
      if($query-exists and $session-query-string = $query-string) then true()
      else false()
    return
    if($result-exists) then session:get-attribute('result')
    else if($query-exists) then 
        
        let $result := util:eval($query-string)
        let $set1 := session:set-attribute('querystring', $query-string)
        let $set2 := session:set-attribute('result', $result)
        return session:get-attribute('result')
        
    else()
};
