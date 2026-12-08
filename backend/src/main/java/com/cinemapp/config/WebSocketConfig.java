package com.cinemapp.config;

import com.cinemapp.security.CorsSettings;
import org.springframework.context.annotation.Lazy;
import org.springframework.context.annotation.Configuration;
import org.springframework.messaging.simp.config.ChannelRegistration;
import org.springframework.messaging.simp.config.MessageBrokerRegistry;
import org.springframework.web.socket.config.annotation.EnableWebSocketMessageBroker;
import org.springframework.web.socket.config.annotation.StompEndpointRegistry;
import org.springframework.web.socket.config.annotation.WebSocketMessageBrokerConfigurer;

// Messaggi in tempo reale (notifiche e risultati del Match).
// Per collegarsi serve il token: i controlli sono in StompAuthInterceptor
@Configuration
@EnableWebSocketMessageBroker
public class WebSocketConfig implements WebSocketMessageBrokerConfigurer {

    private final CorsSettings corsSettings;
    private final StompAuthInterceptor authInterceptor;

    // @Lazy: l'intercettore usa repository e servizi che non devono nascere insieme
    // alla configurazione dei messaggi (altrimenti Spring non riesce a ordinarli)
    public WebSocketConfig(CorsSettings corsSettings, @Lazy StompAuthInterceptor authInterceptor) {
        this.corsSettings = corsSettings;
        this.authInterceptor = authInterceptor;
    }

    @Override
    public void registerStompEndpoints(StompEndpointRegistry registry) {
        registry.addEndpoint("/ws-match")
                .setAllowedOriginPatterns(corsSettings.patterns())
                .withSockJS();
    }

    @Override
    public void configureMessageBroker(MessageBrokerRegistry registry) {
        registry.setApplicationDestinationPrefixes("/app");
        registry.enableSimpleBroker("/topic");
    }

    @Override
    public void configureClientInboundChannel(ChannelRegistration registration) {
        registration.interceptors(authInterceptor);
    }
}
