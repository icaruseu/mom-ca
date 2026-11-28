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

module namespace service="http://www.monasterium.net/NS/service";

declare namespace xrx="http://www.monasterium.net/NS/xrx";

import module namespace auth="http://www.monasterium.net/NS/auth"
    at "../auth/auth.xqm";

declare function service:variable-expression($variables as element(xrx:variables)*) {

    let $variable-string := 
        for $variable in $variables/xrx:variable
        let $name := $variable/xrx:name/text()
        let $expression := $variable/xrx:expression/node()
        return
        ('let ', $name, ' := ', $expression, ' ')
    return
    ('let $x___ := "" ', $variable-string)
};

declare function service:key($atomid as xs:string) {

    tokenize($atomid, '/')[last()]
};

declare function service:compile($service) {

    let $serviceid := $service/xrx:id/text()
    return
    service:preprocess($service, $serviceid)
};

(: the variables a service's rule refers to, directly or through other variables, in declaration order :)
declare function service:rule-variables($service as element(xrx:service)) as element(xrx:variable)* {

    let $variables := $service/xrx:variables/xrx:variable
    let $names := service:referenced-variables($variables, string-join($service/xrx:auth//text(), ' '), ())
    return
    $variables[xrx:name = $names]
};

declare function service:referenced-variables($variables as element(xrx:variable)*, $text as xs:string, $found as xs:string*) as xs:string* {

    let $new :=
        for $name in $variables/xrx:name/string()
        where not($name = $found) and matches($text, concat('\$', substring-after($name, '$'), '(\C|$)'))
        return $name
    return
    if(empty($new)) then $found
    else service:referenced-variables($variables, string-join(($text, $variables[xrx:name = $new]/xrx:expression//text()), ' '), ($found, $new))
};

(: 
    basic wrapper construction for services. The rule runs before the
    service's variables, which may already write, so only the variables the
    rule refers to are computed before it, and the others after it.
:)
declare function service:preprocess($service as element(xrx:service), $serviceid) as element() {

    let $rule := if($service/xrx:auth) then auth:preprocess($service/xrx:auth) else 'false()'
    let $rule-variables := service:rule-variables($service)
    return
    element { 'xrx:service' } {
        
        attribute id { $serviceid },
        '{ ',
        service:variable-expression(<xrx:variables>{ $rule-variables }</xrx:variables>),
        ' return if(', $rule, ') then (',
        service:variable-expression(<xrx:variables>{ $service/xrx:variables/xrx:variable[not(xrx:name = $rule-variables/xrx:name)] }</xrx:variables>),
        ' return ',
        service:parse($service/xrx:body),
        ') else (response:set-status-code(403), ',
        <xrx:body/>,
        ') }'
    }
    
};

(: function parses the service body :)
declare function service:parse($element as element()) as element() {

    element { node-name($element) } {
    
        $element/@*,
        for $child in $element/child::node()
        return
        typeswitch($child)
        
        case element(xrx:sendmail) return
        
            let $mail :=
                root($child)//xrx:emails/xrx:email[xrx:key=$child/xrx:key/text()]/mail
            return
            (
                ' mail:send-email(',
                $mail,
                ', (), "UTF-8") '
            )
            
        case element(xrx:i18n) return
        
            (
                '{ i18n:translate(',
                $child,
                ') }'
            )
            
        case element() return
            
            service:parse($child)
            
        default return $child
        
    }    
};