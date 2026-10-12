package com.cinemapp.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.cors.CorsConfiguration;

import java.util.Arrays;
import java.util.List;

// Da quali siti il browser può chiamare le API (CORS). Le app installate non sono toccate:
// il CORS vale solo nei browser. Si cambia con cinemapp.cors.allowed-origins
// (es. "https://twoseatsapp.com" quando ci sarà un dominio)
@Component
public class CorsSettings {

    private final List<String> patterns;
    private final CorsConfiguration configuration = new CorsConfiguration();

    public CorsSettings(@Value("${cinemapp.cors.allowed-origins}") String allowedOrigins) {
        this.patterns = Arrays.stream(allowedOrigins.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .toList();
        configuration.setAllowedOriginPatterns(patterns);
    }

    public String[] patterns() {
        return patterns.toArray(String[]::new);
    }

    public boolean isAllowed(String origin) {
        return configuration.checkOrigin(origin) != null;
    }
}
