<?xml version="1.0" encoding="UTF-8"?>
<!-- @author: Jochen Graf -->
<xsl:stylesheet xmlns:javaee="http://xmlns.jcp.org/xml/ns/javaee" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="1.0">

  <xsl:param name="project-name"/>

  <!-- betterFORM processes MOM-CA's pages only. On eXist's apps it turns error responses into redirects. -->
  <xsl:template match="//javaee:filter-mapping[javaee:filter-name='XFormsFilter'][javaee:url-pattern='/apps/*']">
    <xsl:element name="filter-mapping" namespace="http://xmlns.jcp.org/xml/ns/javaee">
      <xsl:element name="filter-name" namespace="http://xmlns.jcp.org/xml/ns/javaee">XFormsFilter</xsl:element>
      <xsl:element name="url-pattern" namespace="http://xmlns.jcp.org/xml/ns/javaee">
        <xsl:text>/</xsl:text>
        <xsl:value-of select="$project-name"/>
        <xsl:text>/*</xsl:text>
      </xsl:element>
    </xsl:element>
  </xsl:template>

  <!-- REST serves only forwards from inside eXist and runs no submitted XQuery or XUpdate, because anyone can register an account. -->
  <xsl:template match="//javaee:servlet[javaee:servlet-name='EXistServlet']/javaee:init-param[javaee:param-name='hidden']/javaee:param-value/text()">true</xsl:template>
  <xsl:template match="//javaee:servlet[javaee:servlet-name='EXistServlet']/javaee:init-param[javaee:param-name='xquery-submission' or javaee:param-name='xupdate-submission']/javaee:param-value/text()">disabled</xsl:template>

  <!-- XML-RPC refuses calls without credentials instead of running them as guest. -->
  <xsl:template match="//javaee:servlet[javaee:servlet-name='org.exist.xmlrpc.RpcServlet']/javaee:init-param[javaee:param-name='useDefaultUser']/javaee:param-value/text()">false</xsl:template>

  <!-- Servlets MOM-CA does not use. controller-config.xsl removes their forwards. -->
  <xsl:template match="//javaee:servlet[javaee:servlet-name='JMXServlet' or javaee:servlet-name='milton' or javaee:servlet-name='RestXqServlet' or javaee:servlet-name='ScaleImageJAI' or javaee:servlet-name='OAuthServlet']"/>

  <!-- betterFORM servlets MOM-CA does not use. XFormsPost runs posted XForms for anyone, which can
       read and write local files, FormsServlet lists form files, and inspector shows form state. -->
  <xsl:template match="//javaee:servlet[javaee:servlet-name='XFormsPostServlet' or javaee:servlet-name='FormsServlet' or javaee:servlet-name='inspector']"/>
  <xsl:template match="//javaee:servlet-mapping[javaee:servlet-name='XFormsPostServlet' or javaee:servlet-name='FormsServlet' or javaee:servlet-name='inspector']"/>
  <xsl:template match="//javaee:filter-mapping[javaee:servlet-name = 'XFormsPostServlet']"/>

  <!-- DWR's debug mode adds test pages that list betterFORM's remote methods and offer forms to call them. -->
  <xsl:template match="//javaee:servlet[javaee:servlet-name='Flux']/javaee:init-param[javaee:param-name='debug']/javaee:param-value/text()">false</xsl:template>

  <xsl:template match="@*|*|comment()" priority="-2">
    <xsl:copy>
      <xsl:apply-templates select="@*|node()"/>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
