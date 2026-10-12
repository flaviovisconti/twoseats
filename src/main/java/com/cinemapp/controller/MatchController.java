package com.cinemapp.controller;

import com.cinemapp.dto.match.MatchResult;
import com.cinemapp.dto.match.SwipeMessage;
import lombok.RequiredArgsConstructor;
import org.springframework.messaging.handler.annotation.DestinationVariable;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Controller;

@Controller
@RequiredArgsConstructor
public class MatchController {

    private final SimpMessagingTemplate messagingTemplate;

    @MessageMapping("/swipe/{roomCode}")
    public void handleSwipe(@DestinationVariable String roomCode, SwipeMessage message) {
        if (Boolean.TRUE.equals(message.getIsLiked())) {
            MatchResult result = MatchResult.builder()
                    .tmdbId(message.getTmdbId())
                    .message("It's a match!")
                    .build();

            messagingTemplate.convertAndSend("/topic/match/" + roomCode, result);
        }
    }
}