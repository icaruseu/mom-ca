<?xml version="1.0" encoding="UTF-8"?>
<!-- @author: Jochen Graf -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="1.0">
  <xsl:output method="xml" indent="no"
  omit-xml-declaration="no" 
  doctype-public="-//Mort Bay Consulting//DTD Configure 1.2//EN" 
  doctype-system="http://jetty.mortbay.org/configure_1_2.dtd"/>


  <xsl:template match="//Configure[@id='exist-webapp-context']/Set[@name='contextPath']/text()">
    <xsl:text>/</xsl:text>
  </xsl:template>

  <!-- Jetty's error page would show the exception's message, the error's reason and the Java stack to every visitor. -->
  <xsl:template match="//Configure[@id='exist-webapp-context']">
    <xsl:copy>
      <xsl:apply-templates select="@*|node()"/>
      <Set name="errorHandler">
        <New class="org.exist.jetty.StatusOnlyErrorHandler">
          <Set name="showStacks">false</Set>
          <Set name="showMessageInTitle">false</Set>
        </New>
      </Set>
    </xsl:copy>
  </xsl:template>

  <xsl:template match="@*|*|comment()" priority="-2">
    <xsl:copy>
      <xsl:apply-templates select="@*|node()"/>
    </xsl:copy>
  </xsl:template>  

</xsl:stylesheet>
