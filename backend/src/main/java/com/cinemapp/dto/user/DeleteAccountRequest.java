package com.cinemapp.dto.user;

// Per cancellare l'account serve di nuovo la password
public record DeleteAccountRequest(String password) {
}
