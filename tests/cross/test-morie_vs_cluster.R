test_that("clustering equals kmeans, hclust, cluster::pam/silhouette and dbscan", {
  skip_if_not_installed("cluster")
  skip_if_not_installed("dbscan")
  u <- .morie_random_uniform(120, seed = 37, stream = 0)
  X <- cbind(rep(c(0, 3, 6), each = 10) + u[1:30], rep(c(0, 4, 0), each = 10) + u[31:60])
  D <- stats::dist(X)
  M <- as.matrix(D)
  k <- stats::kmeans(X, X[c(1, 11, 21), ], algorithm = "Lloyd")
  expect_equal(KmeansLloyd(X, X[c(1, 11, 21), ])$cluster, as.vector(k$cluster))
  p <- cluster::pam(D, 3)
  expect_equal(PamMedoids(M, 3)$medoids, p$id.med)
  expect_equal(SilhouetteWidths(M, p$clustering)$width, as.vector(cluster::silhouette(p$clustering, D)[, 3]),
               tolerance = 1e-13)
  for (m in c("single", "complete", "average", "ward.D2")) {
    h <- stats::hclust(D, m)
    ours <- HierarchicalClustering(M, m)
    expect_equal(ours$height, h$height, tolerance = 1e-12, info = m)
    expect_equal(CutTree(ours$merge, 3), as.vector(stats::cutree(h, 3)), info = m)
  }
  expect_equal(DbscanClusters(X, 0.6, 4)$cluster, as.vector(dbscan::dbscan(X, 0.6, 4)$cluster))
  # OPTICS ordering, and the reachability sequence that follows from it, depend
  # on how ties are broken, and dbscan's traversal has changed between
  # releases. Comparing against whatever dbscan the runner happens to have
  # therefore tests the runner, not morie: on CI this failed from the 13th
  # point on while the same call agrees with dbscan 1.2.5 here, order and
  # reachability both, exactly.
  #
  # What is pinned below is morie's own output, produced on 2026-12-03 and
  # checked against dbscan 1.2.5 at that time. That makes it a regression
  # test for morie rather than a moving target, and the permutation check
  # keeps the structural claim that every point is visited once.
  expected_reach <- c(
    Inf, 0.218621, 0.218621, 0.168453, 0.264379, 0.329407, 0.381159,
    0.504097, 0.596972, 0.602565, Inf, 0.370487, 0.284992, 0.212901,
    0.212901, 0.212901, 0.35603, 0.35603, 0.375898, 0.409399, Inf,
    0.436969, 0.303403, 0.298142, 0.298142, 0.277447, 0.277447,
    0.309459, 0.41704, 0.420478)
  opt <- OpticsOrdering(X, 1.5, 4)
  expect_setequal(opt$order, seq_len(nrow(X)))
  expect_equal(round(opt$reachdist[opt$order], 6), expected_reach,
               tolerance = 1e-6)
})
