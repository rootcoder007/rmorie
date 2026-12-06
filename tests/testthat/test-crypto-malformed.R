# Malformed inputs must be refused, never warned about, never crash.
#
# Two reports have had this shape: Liheng Ji's, where a fixed-size argument was
# passed to liboqs before its length was checked, and the 1.5.5 follow-up, where
# &signature[0] was taken on an empty vector. The second one only warned, which
# sounds harmless -- but under options(warn = 2) a warning is an error, so a
# caller asking "is this signature good?" got a stop instead of FALSE.
#
# So the assertion here is not merely "no crash": it is that no malformed input
# produces a warning at all. A refusal (an error) or a FALSE is fine; a warning
# is a defect.

no_warning <- function(label, expr) {
  seen <- NULL
  withCallingHandlers(
    tryCatch(expr, error = function(e) NULL),
    warning = function(cond) {
      seen <<- conditionMessage(cond)
      invokeRestart("muffleWarning")
    }
  )
  if (!is.null(seen)) fail(paste0(label, ": raised a warning: ", seen))
  invisible(NULL)
}

# the lengths that have broken things before: empty, one byte, one short of the
# real size, the real size, one over, and absurdly long
lengths_to_try <- function(real) {
  unique(as.integer(c(0, 1, 2, max(0, real - 1), real, real + 1, real + 4096)))
}
zeros <- function(n) if (n <= 0L) raw(0) else as.raw(rep(0L, n))

test_that("no PQC entry point warns on a malformed key, signature or ciphertext", {
  pqc_ok <- tryCatch({ morie_crypto_slhdsa_keygen(); TRUE }, error = function(e) FALSE)
  skip_if_not(pqc_ok, "no post-quantum backend in this build")
  msg <- charToRaw("malformed-input test")

  withr::with_options(list(warn = 2), {
    # SLH-DSA: the report's own surface
    k <- morie_crypto_slhdsa_keygen()
    s <- morie_crypto_slhdsa_sign(k$sk, msg)
    for (n in lengths_to_try(length(k$pk))) {
      no_warning(paste0("slhdsa verify pk ", n), morie_crypto_slhdsa_verify(zeros(n), msg, s))
    }
    for (n in lengths_to_try(length(s))) {
      no_warning(paste0("slhdsa verify sig ", n), morie_crypto_slhdsa_verify(k$pk, msg, zeros(n)))
    }
    for (n in lengths_to_try(length(k$sk))) {
      no_warning(paste0("slhdsa sign sk ", n), morie_crypto_slhdsa_sign(zeros(n), msg))
    }

    # ML-DSA: where the 1.5.5 defect was
    d <- morie_crypto_mldsa65_keygen()
    ds <- morie_crypto_mldsa65_sign(d$sk, msg)
    for (n in lengths_to_try(length(d$pk))) {
      no_warning(paste0("mldsa verify pk ", n), morie_crypto_mldsa65_verify(zeros(n), msg, ds))
    }
    for (n in lengths_to_try(length(ds))) {
      no_warning(paste0("mldsa verify sig ", n), morie_crypto_mldsa65_verify(d$pk, msg, zeros(n)))
    }

    # ML-KEM: a ciphertext of any length, including empty
    m <- morie_crypto_mlkem768_keygen()
    e <- morie_crypto_mlkem768_encaps(m$pk)
    ct <- if (is.list(e)) e$ct else e
    for (n in lengths_to_try(length(ct))) {
      no_warning(paste0("mlkem decaps ct ", n), morie_crypto_mlkem768_decaps(m$sk, zeros(n)))
    }

    # HQC: the same, both directions
    h <- morie_crypto_hqc_keygen()
    he <- morie_crypto_hqc_encaps(h$pk)
    hct <- if (is.list(he)) he$ct else he
    for (n in lengths_to_try(length(h$pk))) {
      no_warning(paste0("hqc encaps pk ", n), morie_crypto_hqc_encaps(zeros(n)))
    }
    for (n in lengths_to_try(length(hct))) {
      no_warning(paste0("hqc decaps ct ", n), morie_crypto_hqc_decaps(h$sk, zeros(n)))
    }

    # every call above either refused or answered; a warning would have failed
    succeed()
  })
})

test_that("an empty message and an empty aad are not warnings either", {
  pqc_ok <- tryCatch({ morie_crypto_slhdsa_keygen(); TRUE }, error = function(e) FALSE)
  skip_if_not(pqc_ok, "no post-quantum backend in this build")
  withr::with_options(list(warn = 2), {
    k <- morie_crypto_slhdsa_keygen()
    s <- morie_crypto_slhdsa_sign(k$sk, raw(0))
    no_warning("slhdsa empty message", morie_crypto_slhdsa_verify(k$pk, raw(0), s))

    key <- as.raw(rep(1L, 32)); nonce <- as.raw(rep(2L, 12))
    sealed <- morie_crypto_chacha20_poly1305_encrypt(key, nonce, raw(0), raw(0))
    # encrypt() returns list(ct=, tag=), as its own example shows
    expect_silent(morie_crypto_chacha20_poly1305_decrypt(key, nonce, c(sealed$ct, sealed$tag), raw(0)))
    succeed()
  })
})
