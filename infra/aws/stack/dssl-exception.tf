# TEMPORARY: owner decision D-SSL (22 Nov 2026), Testing-only acceptance of the OpenSSL 3.5.9-r1 HIGH
# findings (CVE-2026-107493, -107494, -121482, -124709, -84786 in libssl3/libcrypto3) for the first
# Docs Testing deployment and its dependencies (Identity, Control, Docs), extended on 26 Nov 2026 to
# Work (12:35 UTC) and School (21:30 UTC). Renewed by owner decision 1 Dec 2026 03:17 UTC (OpenSSL
# 3.5.10 still unreleased; same CVEs, Testing only): expires 2026-12-08T00:00:00Z (was 2026-12-01).
# The product repositories' scan wrapper (.github/scripts/scan-image-testing.sh) decides which images
# may be published under it; this file keeps those images out of production and fails closed on expiry:
#
#   P-1  production pins no product image while this file exists (tests/test_dssl_exception.py, CI);
#   P-2  production never pins a digest listed below;
#   E-1  from the expiry on, a Testing `up` with a listed digest is refused (a `down` still plans);
#   T-1  the plan time (plantimestamp()) must be valid and not before the decision.
#
# Add every digest published under the exception here, with its source commit, in the same PR that pins
# it in envs/nonprod.tfvars. Removal (after OpenSSL 3.5.10 images pass the permanent gate): move every
# digest below to withdrawn-images.tf, then delete this file and modules/image-exception-guard, in one
# reviewed PR (report 2026-11-22-testing-temporary-openssl-acceptance, file 02).
locals {
  dssl_exception_expires_utc = "2026-12-08T00:00:00Z"

  dssl_testing_only_image_digests = {
    # "sha256:<64 hex>" = "munaxa-docs/api <commit>: D-SSL Testing-only"

    # Published 23 Nov 2026 (Y-1), pinned by Apply 1.
    "sha256:b69d9481e43269b5061e3f70a421a41b007bac0d3a0e17b49f8906fe78fd4caa" = "munaxa-identity/api 0b94951 (run 45167312831): D-SSL Testing-only"
    "sha256:f44593fa3f0021eb301f9270849cc7498012247b50cbf8a5e8dc586f14616462" = "munaxa-identity/migrate 0b94951 (run 45167312831): D-SSL Testing-only"
    # Published 24 Nov 2026 (Identity sign-in fix identity#28), pinned by the Identity re-pin; the
    # 0b94951 pair above is no longer pinned.
    "sha256:98d494ed016e6702e2bd4fee1533be0d672fcb322a14ea8cc6b4287d8324de1f" = "munaxa-identity/api 6dbf35d (run 45359411701): D-SSL Testing-only"
    "sha256:726ace441fd4a520c01ef3a92162059c92fc6ac267c83e627c62eb85990cc032" = "munaxa-identity/migrate 6dbf35d (run 45359411701): D-SSL Testing-only"
    # Published 25 Nov 2026, pinned by the combined re-pin (report 2026-11-25-combined-testing-rollout);
    # the 6dbf35d Identity pair above is no longer pinned.
    "sha256:d24ee375e3fced5f354b471548ee70ba686085cb90becd0e941545c60dce7277" = "munaxa-identity/api c721a8e (run 45692576016): D-SSL Testing-only"
    "sha256:05487060aed34395fd0e32958d01b1382b38c63cd4ee2ef1e0a8ed95b2370eef" = "munaxa-identity/migrate c721a8e (run 45692576016): D-SSL Testing-only"
    # Published 26 Nov 2026 by publish-images-testing.yml (run 45815404306, identity#31 page CSP fix),
    # pinned by the Identity re-pin (report 2026-11-25-control-login-redesign, file 01); the c721a8e
    # Identity pair above is no longer pinned.
    "sha256:cd3b3180a75778d04b1564f74eed8eea7e1622bbc21e72bae9ec4c66af7f09d9" = "munaxa-identity/api testing-7641300 (run 45815404306): D-SSL Testing-only"
    "sha256:760e16b3e28cf8eb89827988d39b7ebc1c81db8f9d3a33d8336b49eed27b295c" = "munaxa-identity/migrate testing-7641300 (run 45815404306): D-SSL Testing-only"
    # Published 26 Nov 2026 by publish-images-testing.yml (identity#34 merge, after #32 and #33),
    # pinned by the School pin (report 2026-11-26-school-testing); the 7641300 Identity pair above is
    # no longer pinned.
    "sha256:53cadf045e8522fae6a9e70f683b9c5b6cebd352466ccdcaac8bca3ac83b5073" = "munaxa-identity/api testing-101ef90: D-SSL Testing-only"
    "sha256:979d5964d430fae9555f44e3a766dce17b3b82c211a81e10dd2eb8b889b0db30" = "munaxa-identity/api testing-ab390ae: D-SSL Testing-only"
    # Published 29 Nov 2026 by publish-images-testing.yml (identity#37 merge, after #36: self-service
    # password reset through Resend), pinned by the password reset pin (report
    # 2026-11-29-identity-self-service-password-reset); the ab390ae api above is no longer pinned.
    "sha256:4f2d9a3c08e21555cfa39bd25a6be58c988a39705f0f0d21e1c3c4f66893f03f" = "munaxa-identity/api testing-c75c3f3: D-SSL Testing-only"
    "sha256:9d11e0ceddc8d210a497a5c390a81fd93997c083906bec8ef8eba7a8ccfbe196" = "munaxa-identity/migrate testing-101ef90: D-SSL Testing-only"
    # Published 29 Nov 2026 by publish-images-testing.yml (run 46313846095, identity#41 merge, after
    # #38-#40 and #42: invitations, organisation-only bootstrap, two-step step-up, organisations as
    # data), pinned by the test-school switch (report 2026-11-29-school-walkthrough-fixes); the
    # c75c3f3 api and 101ef90 migrate above are no longer pinned.
    "sha256:6c13e5df90f3f8ecb4923c62c0858229f9f0a7b9deb49d28c7edb2781050f0e1" = "munaxa-identity/api testing-4ba5568: D-SSL Testing-only"
    "sha256:301bda7a790683b157017af165f66de516cddb0446cd0afa6ce74b6dec34e951" = "munaxa-identity/migrate testing-4ba5568: D-SSL Testing-only"
    "sha256:6c79f98ede5159aabae316ad2f29c5e85b99e6bc011265a16da4d75fb44f88f0" = "munaxa-control/api 744765d (run 45167349640): D-SSL Testing-only"
    "sha256:0ae0db81a6c1eb07068f8bb330379664f15ec3d4cbcadc519cf968082da723a9" = "munaxa-control/migrate 744765d (run 45167349640): D-SSL Testing-only"
    "sha256:752fea31c1f0ac6dbcdffc0d5d1bfcd0348eb84e5f7008aad77f645275f64ca6" = "munaxa-control/portal 744765d (run 45167349640): D-SSL Testing-only"
    # Published 25 Nov 2026 (control#18 + #16), pinned by the combined re-pin; the 744765d trio above
    # is no longer pinned.
    "sha256:885e694f175a4b7b4fd320b96188422f425ebba66fe49eccdc8d67d9fc57e0e7" = "munaxa-control/api 659c8b8 (run 45692524545): D-SSL Testing-only"
    "sha256:b871492f32224fabd144f5aeb38aab4c099b88415dd5319c0ddf4d3440a065f9" = "munaxa-control/migrate 659c8b8 (run 45692524545): D-SSL Testing-only"
    "sha256:030be8122e190c83eb5d085d55ab823880ee092e26465509f6baa29ec42df2b9" = "munaxa-control/portal 659c8b8 (run 45692524545): D-SSL Testing-only"
    # Published 29 Nov 2026 (control#20 credential delivery), pinned by the Control re-pin (report
    # 2026-11-29-control-credential-delivery). Control migrate is not re-pinned.
    "sha256:77607fbfc950e9c7ca1d1e6ca55b8f1652ed6f766eca09820e94a1c5d60feac1" = "munaxa-control/api testing-5c88e86: D-SSL Testing-only"
    "sha256:21f116527971e18fecc048fe329f7ac82b18fed7eb03f6362091503ffc7d9392" = "munaxa-control/portal testing-5c88e86: D-SSL Testing-only"

    # Published 23 Nov 2026 (Y-1), pinned by Apply 2. munaxa-docs/antivirus passed the permanent gate
    # and is not listed.
    "sha256:febeaca7bb1e58b261677c30cc4aabeec7d00896b40155f89ead903597be073d" = "munaxa-docs/api 9348aab (run 45167367972): D-SSL Testing-only"
    "sha256:28e22b96ada6237abef4f53470c1d13723bb70931ae8dfa774df8d536cbb48cd" = "munaxa-docs/web 9348aab (run 45167367972): D-SSL Testing-only"
    "sha256:4d00650b9759a64889cf2c95a3c10cb508787737af2d69aff64c23ba56e66ae8" = "munaxa-docs/migrate 9348aab (run 45167367972): D-SSL Testing-only"
    # Published 25 Nov 2026 (docs#184, #185, #187), pinned by the combined re-pin; the 9348aab trio above
    # is no longer pinned. The a523f44 images (run 45652258762) were never pinned.
    "sha256:9f8f474ae77f6655da697dddaa8cd18fec80ab592fa5d45105ed168192bbcedf" = "munaxa-docs/api cec7bcc (run 45692480226): D-SSL Testing-only"
    "sha256:b01dd00693778ca361f29e1e14ed31c387e3f8602ebcd6c1a5b6797f8293a061" = "munaxa-docs/web cec7bcc (run 45692480226): D-SSL Testing-only"
    "sha256:e174393d907f6202fe8457970ad2997601043033cffe1b01367c316fdf7d3f07" = "munaxa-docs/migrate cec7bcc (run 45692480226): D-SSL Testing-only"
    # Published 26 Nov 2026 by publish-images-testing.yml (run 45822198363; docs#189, #190, #191),
    # pinned by the Docs re-pin (report 2026-11-26-docs-library-tree); the cec7bcc trio above is no
    # longer pinned.
    "sha256:62a563cb84a020372ddc3370693c6f8556e16a635641276de949f15ba45dd693" = "munaxa-docs/api testing-75cdcc3 (run 45822198363): D-SSL Testing-only"
    "sha256:224bc621630dbc678b76439f6c3398245b2cdc9b2b5f3617c40e9f586a5153ee" = "munaxa-docs/web testing-75cdcc3 (run 45822198363): D-SSL Testing-only"
    "sha256:b5afba103ac07e7786ac92df6fc2e7a67941f5e54a53a05d968deec183c8c5c5" = "munaxa-docs/migrate testing-75cdcc3 (run 45822198363): D-SSL Testing-only"

    # Published 26 Nov 2026 by munaxa-work publish-images-testing.yml after green main CI on ad96f98
    # (work#61 Work exception, owner decision 26 Nov 12:35 UTC), pinned by the Work pin
    # (report 2026-11-26-work-testing-like-docs). First Work images on Testing.
    "sha256:2ea322011ab46b4d041ac3c4f35803835f39d1dfa7be282639f81f1485cb6be7" = "munaxa-work/api testing-ad96f98: D-SSL Testing-only"
    "sha256:3462ef5486a7e158b0c5188d8b483214e54c32b68a792b35b53bbf3770bf4f3d" = "munaxa-work/api testing-60065ed: D-SSL Testing-only"
    "sha256:6aee624db2573255b92f487d1e923dd2f3befa1c8266aaab8fac878c10f99517" = "munaxa-work/admin testing-ad96f98: D-SSL Testing-only"
    "sha256:ac693b0280c0a82a6923eea417817c70392e204daed3f7669ee13ee47fc1041a" = "munaxa-work/migrate testing-ad96f98: D-SSL Testing-only"

    # Published 26 Nov 2026 by munaxa-school publish-images-testing.yml on c51dd62 (school#35 School
    # exception, owner decision 26 Nov 21:30 UTC), pinned by the School pin
    # (report 2026-11-26-school-testing). First School images on Testing.
    "sha256:a6541698a5f58777c8f91464a1bca47be22669e0d2591845d6b3175693c94d03" = "munaxa-school/api testing-c51dd62: D-SSL Testing-only"
    "sha256:b0ed1eff0fd914c04f1d2d5532599d0d9641305d39cab85f4fb49e0f9ef3dbe3" = "munaxa-school/admin testing-c51dd62-nonprod: D-SSL Testing-only"
    "sha256:7aa8a73e581dccefacef01875bf4b85aafd3acb21738c3a59e7ba601d1c2e14a" = "munaxa-school/migrate testing-c51dd62: D-SSL Testing-only"
    # Published 29 Nov 2026 by munaxa-school publish-images-testing.yml (run 46322203782, school#40 merge,
    # after #36-#38 and #41: app access, staff invitations, provisioning invite and reconnect, one-step
    # onboarding, walkthrough fixes), pinned by the test-school switch (report
    # 2026-11-29-school-walkthrough-fixes); the c51dd62 School trio above is no longer pinned.
    "sha256:39caff7ef9215d827c55b336df368f1736b9727fd18bc38e651e638de94ec597" = "munaxa-school/api testing-5f90e49: D-SSL Testing-only"
    "sha256:3d6705e0333d9d66afa18ca60bb6e4c63c6da9f270c9bfceced4cc6ee18e856d" = "munaxa-school/admin testing-5f90e49-nonprod: D-SSL Testing-only"
    "sha256:bdb7958a920a30c5e4b84879988a3ccfd1dabef819585f077fa8c08d24014597" = "munaxa-school/migrate testing-5f90e49: D-SSL Testing-only"
    # Published by publish-images-testing.yml from each product's main head, pinned by the latest-main
    # re-pin of 30 Nov 2026 (report 2026-11-30-testing-latest-main); the digests they replace above are
    # no longer pinned.
    "sha256:769cc60056b3c41f5b51651d1d55d2089f8cde90e2e796f4fff747f652ae4e4c" = "munaxa-identity/api testing-e86abe9 (run 46373816202): D-SSL Testing-only"
    "sha256:3065c90619fddb9e9512b689c78793f577b3342d6d4d79d13bbcf87282a626a9" = "munaxa-identity/migrate testing-e86abe9 (run 46373816202): D-SSL Testing-only"
    "sha256:fd6fa601e7e36a42c53d58026b60085fb0b78e39758ac37101c3711e9be9055b" = "munaxa-control/api testing-b4733e7 (run 46312804046): D-SSL Testing-only"
    "sha256:de9130f11a8146163c3ddc1704bf18bb2be8d90ae4731689f9934a51b291f606" = "munaxa-control/migrate testing-b4733e7 (run 46312804046): D-SSL Testing-only"
    "sha256:89fbe7ffef20081844741e441cc535cd728971d4e78465f8e4cd83a4ad925f4c" = "munaxa-control/portal testing-b4733e7 (run 46312804046): D-SSL Testing-only"
    "sha256:5774e55e1eca355306742909be1de05d79bfeeeb2dd3eab2e8f7748527d4af83" = "munaxa-docs/api testing-0fdb7af (run 45898656681): D-SSL Testing-only"
    "sha256:f76af7ebecb509b0b138bfc2575b82d77ead4f255c4c20fe3d4a001ebde375e5" = "munaxa-docs/web testing-0fdb7af (run 45898656681): D-SSL Testing-only"
    "sha256:be45ad728b7792ee82e821f6f95a7af5dba0ab7a9caf7e0b7b0fa22374621daf" = "munaxa-docs/migrate testing-0fdb7af (run 45898656681): D-SSL Testing-only"
    "sha256:870b9c112c4ab54d214eff4ca7f031e68a5f9088c3d9b6b9f0cf96ecb29c8121" = "munaxa-work/api testing-b7764d1 (run 46377228617): D-SSL Testing-only"
    "sha256:a434bb70e8d53de259e442fbccc99b4c9a39964c7e0a5b39036c2f648d769bad" = "munaxa-work/admin testing-b7764d1 (run 46377228617): D-SSL Testing-only"
    "sha256:aa31750479bb036c7806430de6182b96ef6c4185b11298c3fe901799522669c2" = "munaxa-work/migrate testing-b7764d1 (run 46377228617): D-SSL Testing-only"
    "sha256:49d06d959b29b1719113635279b1c9b7ca7511198b8a51615f9291f9ba53af58" = "munaxa-school/api testing-d581fd2 (run 46374255220): D-SSL Testing-only"
    "sha256:97802a3b5c85001649ee6b63d60ebf01a6590df6e46c0dfd228e85fac2e4aa52" = "munaxa-school/admin testing-d581fd2-nonprod (run 46374255220): D-SSL Testing-only"
    "sha256:f5ba23089fdb2f280cd5b786e5ec36212741c41584fc17f65b2f2936c29daca1" = "munaxa-school/migrate testing-d581fd2 (run 46374255220): D-SSL Testing-only"
    # Published from main after one account across organisations (identity#48, control#22/#23, work#79),
    # pinned by the one-account roll of 30 Nov 2026 (report 2026-11-30-testing-latest-main).
    "sha256:b00b7372d6e705f17faa5929b8e0d19d6471b659883fcd1fafccd7b6f38e6b52" = "munaxa-identity/api testing-b770a4e (run 46420043434): D-SSL Testing-only"
    "sha256:47a71abbebc1b7dfef95d9d12f4d316173b20b66c91404bf57fd20d85f381f16" = "munaxa-identity/migrate testing-b770a4e (run 46420043434): D-SSL Testing-only"
    "sha256:5691aa7a9fee50d33c514059652ba1ab3208cdcf6cb0e533f40b8ab2ed8ad691" = "munaxa-control/api testing-3fe205f (run 46421561584): D-SSL Testing-only"
    "sha256:4160291176fe5bc70d8d6a6a5bc063251e0e710310fd0da36818e145c4f77244" = "munaxa-control/migrate testing-3fe205f (run 46421561584): D-SSL Testing-only"
    "sha256:c7edbc9a3e51f8554d7b93502b299d6ee626a2faf864d56ba7d579c9f8b2b985" = "munaxa-control/portal testing-3fe205f (run 46421561584): D-SSL Testing-only"
    "sha256:ff8722364227afc8446f04dc96591cc02da652336d6db7b42d9ee94efccb59d3" = "munaxa-work/api testing-346ca8b (run 46421407027): D-SSL Testing-only"
    "sha256:c80ca3d422461ae97f7e53132c61ac858ecc75303a2fbc229183022c10182af0" = "munaxa-work/admin testing-346ca8b (run 46421407027): D-SSL Testing-only"
    "sha256:45480160eea07234c925056c1056e561fdb0cf210252775dc108e9f6665ac832" = "munaxa-work/migrate testing-346ca8b (run 46421407027): D-SSL Testing-only"
    # Published from main after the D-SSL renewal to 8 Dec (report 2026-12-01-openssl-exception-renewal),
    # pinned by the full re-pin of 1 Dec 2026. munaxa-docs/antivirus 12b6e07 passed the permanent gate
    # and is not listed.
    "sha256:bfcc55a68320c414696ae0f8bd2f45fb7e9edea22d6cc2b7c2e47219405cd9f6" = "munaxa-identity/api testing-02e8463 (run 46611666239): D-SSL Testing-only"
    "sha256:34e0d9a3d813e7bfcdfeb0a85d99714334797bd72146165c8a7db4e02b6dbd1e" = "munaxa-identity/migrate testing-02e8463 (run 46611666239): D-SSL Testing-only"
    "sha256:e1371aeba6c5a3c06fc8845a827bd699acc40af7a893daba70f31b14b0202fd0" = "munaxa-control/api testing-4bdcf7a (run 46569391140): D-SSL Testing-only"
    "sha256:ce0cbec22cdefc8d715bb68be3bb6b17da4c4fd7107371a00cc604c92ab1e05d" = "munaxa-control/migrate testing-4bdcf7a (run 46569391140): D-SSL Testing-only"
    "sha256:8f5b8d26169840773405ac02e7e45d4e9708d523b0c7e0d9b84d3b0aa3e89029" = "munaxa-control/portal testing-4bdcf7a (run 46569391140): D-SSL Testing-only"
    "sha256:5ca41c5687760564e2476fa2d78a88fd8b12d06859bc8e007d9bf02871661411" = "munaxa-docs/api testing-12b6e07 (run 46570276938): D-SSL Testing-only"
    "sha256:1ef0a9ec86e53a9e01e6c0423289f32c51db3689929c4278eef77e04634f87ad" = "munaxa-docs/web testing-12b6e07 (run 46570276938): D-SSL Testing-only"
    "sha256:0b224ce02da77fecc58639632b00ea788d72e9150a09d610f1c78ddbcfc59ba6" = "munaxa-docs/migrate testing-12b6e07 (run 46570276938): D-SSL Testing-only"
    "sha256:88c78d11338044492b2801bf82e70747e61b41dc8ff086c02f217aa241b008b5" = "munaxa-work/api testing-ba47826 (run 46571287700): D-SSL Testing-only"
    "sha256:78cbb75055223d44725aa17b24bde7ed36d8019f86087b2489c6c646b03c8635" = "munaxa-work/migrate testing-ba47826 (run 46571287700): D-SSL Testing-only"
    "sha256:6f4bee3aa3b90cb8fafe78d10fe72e24e2a9f9a2dfe1c3f3806d331d61d06f09" = "munaxa-work/admin testing-ba47826 (run 46571287700): D-SSL Testing-only"
    # Published 1 Dec 2026 by publish-images-testing.yml (run 46614897876, work#85 OpenSSL 3.5.9-r2, #87
    # demo loader two-step sign-in, #86 sidebar), pinned with the one-test-company apply; the ba47826 Work
    # api and admin above are no longer pinned.
    "sha256:d503fbb759210fbb2e9776849324dabf6c95b464adf42fd51ca8f64bfe71042e" = "munaxa-work/api testing-a01a663 (run 46614897876): D-SSL Testing-only"
    "sha256:65d3d3b9e6cf4470585aded5d42d98bd7376e752a2494f35e36619d4064a32e1" = "munaxa-work/admin testing-a01a663 (run 46614897876): D-SSL Testing-only"
    "sha256:112eb2268fca80c86965bb976d3ea226119020471555cfff64707a83c3d53b24" = "munaxa-school/api testing-7106ec9 (run 46614859437): D-SSL Testing-only"
    "sha256:4f215b1e6e1688bfefb39d4419c950863e6d07644e4746f1b8e4f012b9922d6b" = "munaxa-school/admin testing-7106ec9-nonprod (run 46614859437): D-SSL Testing-only"
    "sha256:a41c55e467ae26e795bdecf778692e3b7d4bf7a6532ec72b43ca8b28e19d13a3" = "munaxa-school/migrate testing-46940f2 (run 46569731163): D-SSL Testing-only"
    # Published 1 Dec 2026 by publish-images-testing.yml, pinned by the Docs sign-in combined apply (report 2026-12-01-docs-sign-in-with-munaxa).
    "sha256:17bf77be09339057cfd594921b35d495509133d9be4c429525db732d7363a806" = "munaxa-identity/api testing-24f8650 (run 46643625538): D-SSL Testing-only"
    "sha256:15353fbbafe3503bf3c51af8a4753d74f22a1e835ff7b7f3e98881b2b5f1cd96" = "munaxa-school/api testing-e587509 (run 46642822432): D-SSL Testing-only"
    "sha256:c6b8df0147cbf5e03185b4d4e7015455c5c3f06171d58128d8d63c34856efdf6" = "munaxa-school/admin testing-e587509-nonprod (run 46642822432): D-SSL Testing-only"
    "sha256:6e7431982263deadf8d30ec8c5ed2e77f1aa09d11eb977da00b5769987dcca82" = "munaxa-work/api testing-e777115 (run 46648182781): D-SSL Testing-only"
    "sha256:75e858ddaaf8e12d1fea531e873d534b743e0b7626f9459e1798ed7cf2a371d8" = "munaxa-work/admin testing-e777115 (run 46648182781): D-SSL Testing-only"
    "sha256:1cb99628fec9d90d6c4550ee13feb5823b46c7649534f39806029267dc172921" = "munaxa-docs/api testing-4f7cb2e (run 46649624721): D-SSL Testing-only"
    "sha256:1cf57420d86e81cd81efdc6f7e2008b38bced22c35982d2960a7f3840c9221f3" = "munaxa-docs/web testing-4f7cb2e (run 46649624721): D-SSL Testing-only"
    # Published 1 Dec 2026 by publish-images-testing.yml (run 46668576622, school#48 bus tracking), pinned
    # by the bus tracking apply (report 2026-12-01-bus-tracking).
    "sha256:6c36e786398970b605eaf3f2ecde152e5856f59a5a9f7b0090cf522f4468a15f" = "munaxa-school/api testing-87f4936 (run 46668576622): D-SSL Testing-only"
    "sha256:bfd3cae55230a7d892c4c623f8d9f293a9a8f9c184e7929d8081701afffed492" = "munaxa-school/admin testing-87f4936-nonprod (run 46668576622): D-SSL Testing-only"
    "sha256:fa6a7307b59ff0ed0d840b97fe954820b7a72f3dd554054282c624e2fad9ded1" = "munaxa-school/migrate testing-87f4936 (run 46668576622): D-SSL Testing-only"
  }
}

module "dssl_exception_guard" {
  source = "../modules/image-exception-guard"

  environment          = var.environment
  expires_utc          = local.dssl_exception_expires_utc
  now_utc              = plantimestamp()
  sessions_running     = var.services_enabled || var.edge_enabled
  testing_only_digests = keys(local.dssl_testing_only_image_digests)
  images               = { for k, v in var.images : k => v }
}
