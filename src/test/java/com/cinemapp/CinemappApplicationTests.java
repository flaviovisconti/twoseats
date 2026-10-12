package com.cinemapp;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.boot.test.context.SpringBootTest;

// Avvia l'intera applicazione: si collega al database configurato in secrets.properties
// (e Hibernate ne aggiorna lo schema). Per questo gira solo con RUN_DB_TESTS=true.
@SpringBootTest
@EnabledIfEnvironmentVariable(named = "RUN_DB_TESTS", matches = "true")
class CinemappApplicationTests {

	@Test
	void contextLoads() {
	}

}
