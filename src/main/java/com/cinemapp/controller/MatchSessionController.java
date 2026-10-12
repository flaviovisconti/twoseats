package com.cinemapp.controller;

import com.cinemapp.dto.match.JoinRoomRequest;
import com.cinemapp.dto.match.MatchOptionsDto;
import com.cinemapp.dto.match.MatchStatusResponse;
import com.cinemapp.dto.match.MatchSwipeRequest;
import com.cinemapp.dto.match.PickRequest;
import com.cinemapp.dto.match.RoomRequest;
import com.cinemapp.dto.match.RoomResponse;
import com.cinemapp.dto.match.RoundDto;
import com.cinemapp.dto.media.GenreDto;
import com.cinemapp.dto.media.ProviderDto;
import com.cinemapp.security.AuthFilter;
import com.cinemapp.service.MatchService;
import com.cinemapp.service.TmdbService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.Comparator;
import java.util.List;
import java.util.UUID;

@RestController
@RequiredArgsConstructor
public class MatchSessionController {

    private static final int MAX_PROVIDERS = 12;

    private final MatchService matchService;
    private final TmdbService tmdbService;

    @PostMapping("/api/match/create")
    public ResponseEntity<RoomResponse> createRoom(@RequestBody RoomRequest request,
                                                   @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.status(HttpStatus.CREATED).body(matchService.create(me, request));
    }

    // Generi e piattaforme tra cui scegliere creando la stanza
    @GetMapping("/api/match/options")
    public ResponseEntity<MatchOptionsDto> getOptions(@RequestParam(defaultValue = "movie") String type) {
        String mediaType = "tv".equals(type) ? "tv" : "movie";
        List<GenreDto> genres = tmdbService.getGenres(mediaType).stream()
                .map(g -> new GenreDto(g.getId(), g.getName()))
                .toList();
        List<ProviderDto> providers = tmdbService.getProviders(mediaType).stream()
                .sorted(Comparator.comparing(
                        p -> p.getDisplayPriority() == null ? Integer.MAX_VALUE : p.getDisplayPriority()))
                .limit(MAX_PROVIDERS)
                .map(p -> new ProviderDto(p.getProviderId(), p.getProviderName(), p.getLogoPath()))
                .toList();
        return ResponseEntity.ok(new MatchOptionsDto(genres, providers));
    }

    @PostMapping("/api/match/join")
    public ResponseEntity<RoomResponse> joinRoom(@RequestBody JoinRoomRequest request,
                                                 @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.join(me, request.roomCode()));
    }

    // Chi c'è nella stanza e chi ha finito il round: l'app lo chiede mentre aspetta
    @GetMapping("/api/match/{roomCode}")
    public ResponseEntity<RoomResponse> getRoom(@PathVariable String roomCode,
                                                @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.room(me, roomCode));
    }

    @PostMapping("/api/match/{roomCode}/start")
    public ResponseEntity<RoomResponse> start(@PathVariable String roomCode,
                                              @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.start(me, roomCode));
    }

    // I titoli del round attuale: stessa lista, nello stesso ordine, per tutti
    @GetMapping("/api/match/{roomCode}/movies")
    public ResponseEntity<RoundDto> getRoundMovies(@PathVariable String roomCode,
                                                   @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.round(me, roomCode));
    }

    @PostMapping("/api/match/{roomCode}/next-round")
    public ResponseEntity<RoundDto> nextRound(@PathVariable String roomCode,
                                              @RequestParam int fromRound,
                                              @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.nextRound(me, roomCode, fromRound));
    }

    @PostMapping("/api/match/swipe")
    public ResponseEntity<Void> submitSwipe(@RequestBody MatchSwipeRequest request,
                                            @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        matchService.swipe(me, request.getRoomCode(), request.getTmdbId(), Boolean.TRUE.equals(request.getIsLiked()));
        return ResponseEntity.status(HttpStatus.CREATED).build();
    }

    @PostMapping("/api/match/finish/{roomCode}")
    public ResponseEntity<MatchStatusResponse> finishRound(@PathVariable String roomCode,
                                                           @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.finish(me, roomCode));
    }

    // Chi ha creato la stanza mostra i risultati senza aspettare chi non ha finito
    @PostMapping("/api/match/{roomCode}/close")
    public ResponseEntity<MatchStatusResponse> close(@PathVariable String roomCode,
                                                     @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.close(me, roomCode));
    }

    // Controllo di riserva per chi aspetta, se il messaggio WebSocket si è perso
    @GetMapping("/api/match/{roomCode}/result")
    public ResponseEntity<MatchStatusResponse> getResult(@PathVariable String roomCode,
                                                         @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.result(me, roomCode));
    }

    @PostMapping("/api/match/{roomCode}/pick")
    public ResponseEntity<MatchStatusResponse> pick(@PathVariable String roomCode,
                                                    @RequestBody PickRequest request,
                                                    @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        return ResponseEntity.ok(matchService.pick(me, roomCode, request.tmdbId()));
    }
}
