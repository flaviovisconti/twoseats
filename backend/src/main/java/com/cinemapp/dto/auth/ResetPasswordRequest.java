package com.cinemapp.dto.auth;

// token = il codice del link arrivato per email
public record ResetPasswordRequest(String token, String password) {
}
