package com.example.jca_crypto_demo;

import java.security.MessageDigest;

public class Hashing {
    public static byte[] sha256(byte[] input) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        return digest.digest(input);
    }

    public static byte[] sha512(byte[] input) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-512");
        return digest.digest(input);
    }
}
