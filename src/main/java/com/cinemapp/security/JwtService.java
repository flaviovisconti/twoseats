package com.cinemapp.security;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import tools.jackson.databind.json.JsonMapper;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.Map;
import java.util.UUID;

// Token di accesso JWT firmati con HMAC-SHA256.
// Il token dice "chi sei" (sub = id utente), "fino a quando vale" (exp) e la versione
// dei token dell'utente (ver): quando l'utente cambia password o esce da tutti i dispositivi
// la versione sale e i token vecchi smettono di valere.
@Service
public class JwtService {

    private static final Duration VALIDITY = Duration.ofDays(30);
    private static final String HEADER = base64Url("{\"alg\":\"HS256\",\"typ\":\"JWT\"}".getBytes(StandardCharsets.UTF_8));

    private final ObjectMapper json = JsonMapper.builder().build();
    private final byte[] secret;

    public JwtService(@Value("${app.jwt.secret}") String secret) {
        if (secret == null || secret.length() < 32) {
            throw new IllegalStateException("app.jwt.secret deve avere almeno 32 caratteri (vedi secrets.properties)");
        }
        this.secret = secret.getBytes(StandardCharsets.UTF_8);
    }

    public record Claims(UUID userId, int version) {
    }

    public String createToken(UUID userId) {
        return createToken(userId, 0);
    }

    public String createToken(UUID userId, int version) {
        long expiresAt = Instant.now().plus(VALIDITY).getEpochSecond();
        String payload = base64Url(json.writeValueAsBytes(
                Map.of("sub", userId.toString(), "exp", expiresAt, "ver", version)));
        String unsigned = HEADER + "." + payload;
        return unsigned + "." + sign(unsigned);
    }

    // Restituisce l'id utente se il token è integro e non scaduto, altrimenti lancia InvalidTokenException
    public UUID verify(String token) {
        return parse(token).userId();
    }

    // Come verify, con anche la versione (0 per i token creati prima delle versioni)
    public Claims parse(String token) {
        String[] parts = token == null ? new String[0] : token.split("\\.");
        if (parts.length != 3 || !HEADER.equals(parts[0])) {
            throw new InvalidTokenException("Token non valido");
        }

        String expected = sign(parts[0] + "." + parts[1]);
        // Confronto a tempo costante: non rivela quanti caratteri della firma sono giusti
        if (!MessageDigest.isEqual(expected.getBytes(StandardCharsets.US_ASCII),
                parts[2].getBytes(StandardCharsets.US_ASCII))) {
            throw new InvalidTokenException("Firma del token non valida");
        }

        try {
            JsonNode payload = json.readTree(Base64.getUrlDecoder().decode(parts[1]));
            if (payload.get("exp").asLong() < Instant.now().getEpochSecond()) {
                throw new InvalidTokenException("Sessione scaduta: accedi di nuovo");
            }
            JsonNode ver = payload.get("ver");
            return new Claims(UUID.fromString(payload.get("sub").asString()), ver == null ? 0 : ver.asInt());
        } catch (InvalidTokenException e) {
            throw e;
        } catch (Exception e) {
            throw new InvalidTokenException("Token non valido");
        }
    }

    private String sign(String data) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret, "HmacSHA256"));
            return base64Url(mac.doFinal(data.getBytes(StandardCharsets.US_ASCII)));
        } catch (Exception e) {
            throw new IllegalStateException("Impossibile firmare il token", e);
        }
    }

    private static String base64Url(byte[] bytes) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    public static class InvalidTokenException extends RuntimeException {
        public InvalidTokenException(String message) {
            super(message);
        }
    }
}
