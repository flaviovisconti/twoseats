package com.cinemapp.dto.match;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;
import java.util.Map;

// Esito di un round. Le liste restano vuote finché il round non è concluso
@Data
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MatchStatusResponse {
    private Integer round;
    private Boolean complete;
    private Integer finishedCount;          // chi ha già votato
    private Integer memberCount;
    private Integer participants;           // chi ha votato e conta nei risultati
    private List<String> matchedTmdbIds;    // piaciuti a tutti
    private List<String> majorityTmdbIds;   // piaciuti a più della metà, ma non a tutti
    private Map<String, Long> likeCounts;   // Mi piace per titolo
    private String pickedTmdbId;            // titolo scelto con "Lo guardiamo" in questo round
}
