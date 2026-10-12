package com.cinemapp.config;

import com.cinemapp.repository.MatchSessionRepository;
import com.cinemapp.security.JwtService;
import com.cinemapp.security.TokenVersions;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.MessagingException;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.messaging.support.MessageHeaderAccessor;
import org.springframework.stereotype.Component;

import java.security.Principal;
import java.util.UUID;

// Controlli sui messaggi in tempo reale: per collegarsi serve il token (intestazione
// Authorization della CONNECT) e ognuno può ascoltare solo le proprie notifiche
// e le stanze del Match in cui è entrato. L'app non può inviare messaggi
@Component
@RequiredArgsConstructor
public class StompAuthInterceptor implements ChannelInterceptor {

    private static final String NOTIFICATIONS = "/topic/notifications/";
    private static final String MATCH = "/topic/match/";

    private final JwtService jwtService;
    private final TokenVersions tokenVersions;
    private final MatchSessionRepository matchSessionRepository;

    @Override
    public Message<?> preSend(Message<?> message, MessageChannel channel) {
        StompHeaderAccessor accessor = MessageHeaderAccessor.getAccessor(message, StompHeaderAccessor.class);
        if (accessor == null || accessor.getCommand() == null) return message;

        switch (accessor.getCommand()) {
            case CONNECT -> accessor.setUser(authenticate(accessor.getFirstNativeHeader("Authorization")));
            case SUBSCRIBE -> checkSubscription(accessor.getUser(), accessor.getDestination());
            case SEND -> throw new MessagingException("Invio non consentito");
            default -> { }
        }
        return message;
    }

    private Principal authenticate(String header) {
        if (header == null || !header.startsWith("Bearer ")) {
            throw new MessagingException("Accesso richiesto");
        }
        try {
            JwtService.Claims claims = jwtService.parse(header.substring("Bearer ".length()));
            Integer current = tokenVersions.current(claims.userId()).orElse(null);
            if (current == null || current != claims.version()) throw new MessagingException("Sessione scaduta");
            String userId = claims.userId().toString();
            return () -> userId;
        } catch (JwtService.InvalidTokenException e) {
            throw new MessagingException(e.getMessage());
        }
    }

    private void checkSubscription(Principal user, String destination) {
        if (user == null || destination == null) throw new MessagingException("Accesso richiesto");
        UUID userId = UUID.fromString(user.getName());
        if (destination.startsWith(NOTIFICATIONS)) {
            if (!destination.substring(NOTIFICATIONS.length()).equals(userId.toString())) {
                throw new MessagingException("Puoi ricevere solo le tue notifiche");
            }
        } else if (destination.startsWith(MATCH)) {
            String roomCode = destination.substring(MATCH.length());
            if (!matchSessionRepository.isMember(roomCode, userId)) {
                throw new MessagingException("Non fai parte di questa stanza");
            }
        } else {
            throw new MessagingException("Canale non consentito");
        }
    }
}
