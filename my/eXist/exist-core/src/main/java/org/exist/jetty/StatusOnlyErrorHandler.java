package org.exist.jetty;

import java.io.IOException;
import java.io.Writer;

import javax.servlet.http.HttpServletRequest;

import org.eclipse.jetty.http.HttpStatus;
import org.eclipse.jetty.servlet.ErrorPageErrorHandler;

/**
 * Jetty's error page shows the reason an error was raised with, which can
 * name database paths. This handler shows only the status text.
 */
public class StatusOnlyErrorHandler extends ErrorPageErrorHandler {

    @Override
    protected void writeErrorPage(final HttpServletRequest request, final Writer writer, final int code, final String message, final boolean showStacks) throws IOException {
        super.writeErrorPage(request, writer, code, HttpStatus.getMessage(code), false);
    }
}
