package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MatchStatusResponse {
    private Integer round;
    private Boolean bothFinished;
    private List<String> matchedTmdbIds; // vuota finché non hanno finito entrambi
}
