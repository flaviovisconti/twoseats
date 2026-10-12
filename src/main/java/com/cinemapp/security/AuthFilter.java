package com.cinemapp.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.UUID;

// Ogni chiamata alle API (tranne login e registrazione) deve avere
// "Authorization: Bearer <token>". L'id dell'utente autenticato finisce
// nell'attributo USER_ID della richiesta: i controller usano quello,
// mai un userId mandato dall'app.
@Component
@RequiredArgsConstructor
public class AuthFilter extends OncePerRequestFilter {

    public static final String USER_ID = "authenticatedUserId";

    private final JwtService jwtService;
    private final TokenVersions tokenVersions;
    private final CorsSettings corsSettings;

    @Override
    protected boolean shouldNotFilter(HttpServletRequest request) {
        String path = request.getRequestURI();
        return !path.startsWith("/api/")
                || path.startsWith("/api/auth/")
                // Le richieste "preflight" del browser (CORS) non hanno il token
                || "OPTIONS".equalsIgnoreCase(request.getMethod());
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        String header = request.getHeader("Authorization");
        if (header == null || !header.startsWith("Bearer ")) {
            reject(request, response, "Accesso richiesto");
            return;
        }

        try {
            JwtService.Claims claims = jwtService.parse(header.substring("Bearer ".length()));
            // Token di un account cancellato o di una versione vecchia (password cambiata, uscita ovunque)
            Integer current = tokenVersions.current(claims.userId()).orElse(null);
            if (current == null || current != claims.version()) {
                reject(request, response, "Sessione scaduta: accedi di nuovo");
                return;
            }
            request.setAttribute(USER_ID, claims.userId());
        } catch (JwtService.InvalidTokenException e) {
            reject(request, response, e.getMessage());
            return;
        }

        chain.doFilter(request, response);
    }

    private void reject(HttpServletRequest request, HttpServletResponse response, String message) throws IOException {
        response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
        response.setContentType("application/json;charset=UTF-8");
        // Senza questa intestazione il browser nasconderebbe il 401 dietro un errore CORS
        // (solo per le origini ammesse)
        String origin = request.getHeader("Origin");
        if (origin != null && corsSettings.isAllowed(origin)) {
            response.setHeader("Access-Control-Allow-Origin", origin);
            response.setHeader("Vary", "Origin");
        }
        response.getWriter().write("{\"status\":401,\"error\":\"Unauthorized\",\"message\":\""
                + message.replace("\"", "'") + "\"}");
    }
}
