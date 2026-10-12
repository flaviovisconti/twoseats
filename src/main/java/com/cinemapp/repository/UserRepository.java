package com.cinemapp.repository;

import com.cinemapp.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {
    Optional<User> findByEmail(String email);
    boolean existsByUsernameIgnoreCase(String username);
    boolean existsByEmailIgnoreCase(String email);
    Optional<User> findByEmailIgnoreCase(String email);

    // Prima chi inizia con il testo cercato, poi chi lo contiene
    @org.springframework.data.jpa.repository.Query(
            "SELECT u FROM User u WHERE LOWER(u.username) LIKE LOWER(CONCAT('%', :q, '%')) " +
            "ORDER BY CASE WHEN LOWER(u.username) LIKE LOWER(CONCAT(:q, '%')) THEN 0 ELSE 1 END, u.username")
    java.util.List<User> searchByUsername(@org.springframework.data.repository.query.Param("q") String q,
                                          org.springframework.data.domain.Pageable pageable);
}