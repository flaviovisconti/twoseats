package com.cinemapp.dto.home;

import com.cinemapp.dto.media.MediaDto;

import java.util.List;

// "Sorprendimi": un titolo pescato a caso tra quelli che rispettano le scelte dell'utente.
// details: generi, durata, voto TMDB; service: dove vederlo in abbonamento (null se non c'è)
public record SurpriseDto(MediaDto item, List<String> details, String service, boolean onMyServices) {
}
