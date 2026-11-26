<?xml version="1.0" encoding="UTF-8"?>
<!-- @author: Jochen Graf -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:exist="http://exist.sourceforge.net/NS/exist" version="1.0">

  <xsl:param name="project-name"/>
  <xsl:param name="xrx-live-db-base-collection-path"/>

  <!-- Forwards to servlets that web.xsl removes, and eXist's sample collections. -->
  <xsl:template match="//exist:forward[@servlet='jnlp' or @servlet='milton' or @servlet='RestXqServlet' or @servlet='OAuthServlet' or @servlet='ScaleImageJAI' or @servlet='JMXServlet']"/>
  <xsl:template match="//exist:root[@pattern='/apps/library' or @pattern='/apps/tamboti' or @pattern='/solutions']"/>

  <xsl:template match="//exist:root[@pattern='.*'][@path='/']">

    <xsl:element name="exist:root">
      <xsl:attribute name="pattern">
        <xsl:text>/</xsl:text>
        <xsl:value-of select="$project-name"/>
        <xsl:text>/</xsl:text>
      </xsl:attribute>

      <xsl:attribute name="path">
        <xsl:value-of select="$xrx-live-db-base-collection-path"/>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="$project-name"/>
        <xsl:text>/</xsl:text>
      </xsl:attribute>
    </xsl:element>

    <!--
      all other requests are passed through.
     -->
    <exist:root pattern=".*" path="/"/>
    <xsl:apply-templates/>
  </xsl:template>

  <xsl:template match="@*|*|comment()" priority="-2">
    <xsl:copy>
      <xsl:apply-templates select="@*|node()"/>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
