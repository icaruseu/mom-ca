<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" version="1.0">
  <xsl:output method="xml" indent="no"
  omit-xml-declaration="no"
  doctype-public="-//Jetty//Configure//EN"
  doctype-system="https://www.eclipse.org/jetty/configure_9_3.dtd"/>

  <!-- Excluded user agents, Jetty's default included, make Jetty send
       "Vary: User-Agent", which splits every cached page per browser version. -->
  <xsl:template match="Set[@name='excludedAgentPatterns']">
    <Set name="excludedAgentPatterns"><Array type="String"/></Set>
  </xsl:template>

  <xsl:template match="@*|*|comment()" priority="-2">
    <xsl:copy>
      <xsl:apply-templates select="@*|node()"/>
    </xsl:copy>
  </xsl:template>

</xsl:stylesheet>
