package com.cinemapp.config;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.core.Ordered;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

// Intestazioni di sicurezza di base su ogni risposta
@Component
@Order(Ordered.HIGHEST_PRECEDENCE)
public class SecurityHeadersFilter extends OncePerRequestFilter {

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        // Il browser non deve "indovinare" il tipo dei file
        response.setHeader("X-Content-Type-Options", "nosniff");
        // Le pagine dell'app non si possono incorniciare in altri siti (contro il clickjacking)
        response.setHeader("X-Frame-Options", "DENY");
        // Agli altri siti si manda solo l'origine, non l'indirizzo completo
        response.setHeader("Referrer-Policy", "strict-origin-when-cross-origin");
        // Con HTTPS (es. dietro un tunnel) il browser userà sempre HTTPS per un anno
        if (request.isSecure()) {
            response.setHeader("Strict-Transport-Security", "max-age=31536000");
        }
        chain.doFilter(request, response);
    }
}
