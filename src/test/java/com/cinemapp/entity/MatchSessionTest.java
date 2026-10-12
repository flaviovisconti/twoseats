package com.cinemapp.entity;

import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class MatchSessionTest {

    private User user(String name) {
        return User.builder().id(UUID.randomUUID()).username(name).build();
    }

    private MatchSession room(int people) {
        User host = user("host");
        MatchSession session = MatchSession.builder().host(host).currentRound(1).build();
        session.addMember(host);
        for (int i = 1; i < people; i++) session.addMember(user("p" + i));
        return session;
    }

    @Test
    void ilRoundFinisceQuandoHannoVotatoTutti() {
        MatchSession session = room(3);
        session.getMembers().get(0).setFinishedRound(1);
        session.getMembers().get(1).setFinishedRound(1);
        assertThat(session.isRoundComplete()).isFalse();

        session.getMembers().get(2).setFinishedRound(1);
        assertThat(session.isRoundComplete()).isTrue();
    }

    @Test
    void chiHaCreatoLaStanzaPuoChiudereIlRoundConAlmenoDueVoti() {
        MatchSession session = room(4);
        session.getMembers().get(0).setFinishedRound(1);
        session.setClosedRound(1);
        assertThat(session.isRoundComplete()).isFalse(); // ha votato solo una persona

        session.getMembers().get(1).setFinishedRound(1);
        assertThat(session.isRoundComplete()).isTrue();
    }

    @Test
    void iVotiDelRoundPrecedenteNonContano() {
        MatchSession session = room(2);
        session.getMembers().forEach(m -> m.setFinishedRound(1));
        session.setCurrentRound(2);
        assertThat(session.isRoundComplete()).isFalse();
    }
}
