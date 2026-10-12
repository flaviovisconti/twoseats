package com.cinemapp.controller;

import com.cinemapp.dto.match.MatchStatusResponse;
import com.cinemapp.dto.match.MatchSwipeRequest;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.MatchSwipe;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MatchSessionRepository;
import com.cinemapp.repository.MatchSwipeRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.security.AuthFilter;
import org.springframework.web.bind.annotation.RequestAttribute;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
public class MatchSwipeController {

    private final MatchSwipeRepository matchSwipeRepository;
    private final MatchSessionRepository matchSessionRepository;
    private final UserRepository userRepository;
    private final SimpMessagingTemplate messagingTemplate;

    @PostMapping("/api/match/swipe")
    @Transactional
    public ResponseEntity<Void> submitSwipe(@RequestBody MatchSwipeRequest request, @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        MatchSession session = findSession(request.getRoomCode());
        User user = userRepository.findById(me)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));

        if (!isInSession(session, user.getId())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Non fai parte di questa stanza");
        }

        // Se lo stesso film viene votato di nuovo (es. rientrando nella stanza)
        // aggiorno il voto invece di creare un doppione
        int round = session.roundOrDefault();
        MatchSwipe swipe = matchSwipeRepository
                .findVote(session.getId(), user.getId(), request.getTmdbId(), round)
                .orElseGet(() -> MatchSwipe.builder()
                        .session(session)
                        .user(user)
                        .tmdbId(request.getTmdbId())
                        .round(round)
                        .build());
        swipe.setIsLiked(request.getIsLiked());

        matchSwipeRepository.save(swipe);

        return ResponseEntity.status(HttpStatus.CREATED).build();
    }

    @PostMapping("/api/match/finish/{roomCode}")
    @Transactional
    public ResponseEntity<MatchStatusResponse> finishRound(
            @PathVariable String roomCode,
            @RequestAttribute(AuthFilter.USER_ID) UUID userId) {

        // Lettura con lock: se i due finiscono insieme, uno aspetta l'altro
        MatchSession session = matchSessionRepository.findByRoomCodeForUpdate(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));

        if (session.getUser1().getId().equals(userId)) {
            session.setUser1Finished(true);
        } else if (session.getUser2() != null && session.getUser2().getId().equals(userId)) {
            session.setUser2Finished(true);
        } else {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Non fai parte di questa stanza");
        }

        MatchStatusResponse status = buildStatus(session);
        if (status.getBothFinished()) {
            session.setStatus(MatchSession.MatchStatus.COMPLETED);
            // Avviso in tempo reale chi sta già aspettando
            messagingTemplate.convertAndSend("/topic/match/" + roomCode, status.getMatchedTmdbIds());
        }
        matchSessionRepository.save(session);

        // Chi finisce per secondo riceve subito i risultati, senza dipendere dal WebSocket
        return ResponseEntity.ok(status);
    }

    // Controllo di riserva per chi aspetta: se il messaggio WebSocket si è perso,
    // l'app chiede qui se il partner ha finito
    @GetMapping("/api/match/{roomCode}/result")
    @Transactional(readOnly = true)
    public ResponseEntity<MatchStatusResponse> getResult(@PathVariable String roomCode) {
        return ResponseEntity.ok(buildStatus(findSession(roomCode)));
    }

    private MatchStatusResponse buildStatus(MatchSession session) {
        boolean bothFinished = Boolean.TRUE.equals(session.getUser1Finished())
                && Boolean.TRUE.equals(session.getUser2Finished());

        List<String> matched = bothFinished
                ? matchSwipeRepository.findMutualLikes(
                        session.getId(),
                        session.getUser1().getId(),
                        session.getUser2().getId(),
                        session.roundOrDefault())
                : List.of();

        return MatchStatusResponse.builder()
                .round(session.roundOrDefault())
                .bothFinished(bothFinished)
                .matchedTmdbIds(matched)
                .build();
    }

    private MatchSession findSession(String roomCode) {
        return matchSessionRepository.findByRoomCode(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));
    }

    private boolean isInSession(MatchSession session, UUID userId) {
        return session.getUser1().getId().equals(userId)
                || (session.getUser2() != null && session.getUser2().getId().equals(userId));
    }
}
