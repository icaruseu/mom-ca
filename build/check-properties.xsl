<?xml version="1.0" encoding="UTF-8"?>
<!-- Lists the leaf elements of the input document that the document $local lacks. -->
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="1.0">

  <xsl:output method="text"/>

  <xsl:param name="local"/>

  <xsl:variable name="local-paths">
    <xsl:for-each select="document($local)//*">
      <xsl:call-template name="path"/>
      <xsl:text> </xsl:text>
    </xsl:for-each>
  </xsl:variable>

  <xsl:template match="/">
    <xsl:for-each select="//*[not(*)]">
      <xsl:variable name="path">
        <xsl:call-template name="path"/>
      </xsl:variable>
      <xsl:if test="not(contains(concat(' ', $local-paths), concat(' ', $path, ' ')))">
        <xsl:value-of select="concat($path, ' ')"/>
      </xsl:if>
    </xsl:for-each>
  </xsl:template>

  <xsl:template name="path">
    <xsl:for-each select="ancestor-or-self::*">
      <xsl:value-of select="concat('/', local-name())"/>
    </xsl:for-each>
  </xsl:template>

</xsl:stylesheet>
