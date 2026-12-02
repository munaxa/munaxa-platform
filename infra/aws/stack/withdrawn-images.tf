# Image digests that were published to ECR and must never be pinned again, in Testing or production.
# ECR tags are immutable, so the images stay in their repositories; this list is what keeps them out
# of a plan. var.images refuses any of them (variables.tf), whatever repository path names them.
#
# Add a digest here the moment its scan or an owner decision withdraws it, with the reason, and add
# a run to tests/stack.tftest.hcl that proves it is refused. Remove one only by an owner decision.
#
# Sources: dssl-exception.tf as it stood on 2 Dec 2026 (D-SSL block below); ECR scans and digests in agent reports 2026-11-08-first-testing-release-preparation
# (sections 13 to 15), 2026-11-12-identity-image-publication, 2026-11-13-identity-cve-2026-4738-
# remediation and 2026-11-20-rds-rotation-and-docs-first-approvals (file 04), and the security
# report docs/security/2026-11-20-cross-repository-vulnerability-remediation.md.
locals {
  withdrawn_image_digests = {
    # munaxa-control a24c568 (8 Nov): node:22-bookworm-slim, 7 HIGH each in apt, util-linux, zlib and
    # glibc; no Debian fix (control#11 moves Control to the Identity Alpine base).
    "sha256:d6bf8c3c9bdd9b2d6bf67e16412f9a1bfdda19fdf67ff47cee627c63c41b7ce1" = "munaxa-control/api a24c568: 7 HIGH"
    "sha256:203079c9ecda08a16803a9fc9785f51aa5930706dd1c119a7edc3aceb2822c18" = "munaxa-control/migrate a24c568: 7 HIGH"
    "sha256:5a76933c875444c7f6a4067c6219eef4c25698b4e6e924a9b2a5fd69e89c63b1" = "munaxa-control/portal a24c568: 7 HIGH"

    # munaxa-work b490b25 (8 Nov): the floating node:22-alpine tag with zlib 1.3.2-r1, CVE-2026-4738
    # CRITICAL in the api scan. admin and migrate were built FROM the same tag in the same run, so
    # they carry the same zlib; withdrawn with the api (work#33 pins the base with zlib 1.4-r0).
    "sha256:39a89a6fa02c556a7c135c6b5fd801ba563c0bc62883ab2f8cd863db929e3d2e" = "munaxa-work/api b490b25: CVE-2026-4738 CRITICAL"
    "sha256:c06bb7ef50f21f857ddab1f762f8500110d7c90b03b616347a53f3afdb731fdf" = "munaxa-work/admin b490b25: zlib 1.3.2-r1 (CVE-2026-4738)"
    "sha256:ca8c02d9e67cb703b85da4f91e3042234052529c85e7c9f42e0a4966613350fe" = "munaxa-work/migrate b490b25: zlib 1.3.2-r1 (CVE-2026-4738)"

    # munaxa-identity 5a5994f (12 Nov): zlib 1.3.2-r1, CVE-2026-4738 CRITICAL; replaced by 2db6ed9.
    "sha256:848d33c086ae72f6b478bc605b97e64628dcae00477e751a170847b7ea565c97" = "munaxa-identity/api 5a5994f: CVE-2026-4738 CRITICAL"
    "sha256:df44505d9ec562020c659b47c58289ef88d7533aa7e9ed23d74f237a0d6c3ada" = "munaxa-identity/migrate 5a5994f: CVE-2026-4738 CRITICAL"

    # munaxa-identity 5277d71 (8 Nov): before the security hardening (identity#7 to #17), owner decision.
    "sha256:71d01fdf82b8d92032d7580963e9ecdb263c8a2533484c5e8701dca1e93c8156" = "munaxa-identity/api 5277d71: pre-hardening"
    "sha256:d175ef37601673dc744144d62a15515b4b0823f1dd21204753f37d158e2a0820" = "munaxa-identity/migrate 5277d71: pre-hardening"

    # munaxa-identity 2db6ed9 (13 Nov): OpenSSL 3.5.9-r1, 5 HIGH (D-SSL); replaced in Apply 1.
    "sha256:9a8c6ebdc9a5ff33f07bb56760e3856f5a7819550b737db72bba4b0d794b3c3b" = "munaxa-identity/api 2db6ed9: OpenSSL 3.5.9 HIGH"
    "sha256:5f3bdcce0bef560da5c9843a9be583e3c53508b0e8d11754213eb6df8734b874" = "munaxa-identity/migrate 2db6ed9: OpenSSL 3.5.9 HIGH"

    # D-SSL-2026-11 (retired 2 Dec 2026, report 2026-12-02-testing-latest-versions): every Alpine image
    # published 23 Nov to 1 Dec 2026 under the Testing-only OpenSSL 3.5.9 exception (5 HIGH CVEs in
    # libssl3/libcrypto3; owner decision 22 Nov, renewed 1 Dec to 8 Dec). OpenSSL 3.5.10-r0 fixes them;
    # dssl-exception.tf and modules/image-exception-guard are deleted in the same change.
    "sha256:b69d9481e43269b5061e3f70a421a41b007bac0d3a0e17b49f8906fe78fd4caa" = "munaxa-identity/api 0b94951 (run 45167312831): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:f44593fa3f0021eb301f9270849cc7498012247b50cbf8a5e8dc586f14616462" = "munaxa-identity/migrate 0b94951 (run 45167312831): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:98d494ed016e6702e2bd4fee1533be0d672fcb322a14ea8cc6b4287d8324de1f" = "munaxa-identity/api 6dbf35d (run 45359411701): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:726ace441fd4a520c01ef3a92162059c92fc6ac267c83e627c62eb85990cc032" = "munaxa-identity/migrate 6dbf35d (run 45359411701): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:d24ee375e3fced5f354b471548ee70ba686085cb90becd0e941545c60dce7277" = "munaxa-identity/api c721a8e (run 45692576016): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:05487060aed34395fd0e32958d01b1382b38c63cd4ee2ef1e0a8ed95b2370eef" = "munaxa-identity/migrate c721a8e (run 45692576016): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:cd3b3180a75778d04b1564f74eed8eea7e1622bbc21e72bae9ec4c66af7f09d9" = "munaxa-identity/api testing-7641300 (run 45815404306): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:760e16b3e28cf8eb89827988d39b7ebc1c81db8f9d3a33d8336b49eed27b295c" = "munaxa-identity/migrate testing-7641300 (run 45815404306): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:53cadf045e8522fae6a9e70f683b9c5b6cebd352466ccdcaac8bca3ac83b5073" = "munaxa-identity/api testing-101ef90: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:979d5964d430fae9555f44e3a766dce17b3b82c211a81e10dd2eb8b889b0db30" = "munaxa-identity/api testing-ab390ae: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:4f2d9a3c08e21555cfa39bd25a6be58c988a39705f0f0d21e1c3c4f66893f03f" = "munaxa-identity/api testing-c75c3f3: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:9d11e0ceddc8d210a497a5c390a81fd93997c083906bec8ef8eba7a8ccfbe196" = "munaxa-identity/migrate testing-101ef90: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6c13e5df90f3f8ecb4923c62c0858229f9f0a7b9deb49d28c7edb2781050f0e1" = "munaxa-identity/api testing-4ba5568: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:301bda7a790683b157017af165f66de516cddb0446cd0afa6ce74b6dec34e951" = "munaxa-identity/migrate testing-4ba5568: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6c79f98ede5159aabae316ad2f29c5e85b99e6bc011265a16da4d75fb44f88f0" = "munaxa-control/api 744765d (run 45167349640): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:0ae0db81a6c1eb07068f8bb330379664f15ec3d4cbcadc519cf968082da723a9" = "munaxa-control/migrate 744765d (run 45167349640): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:752fea31c1f0ac6dbcdffc0d5d1bfcd0348eb84e5f7008aad77f645275f64ca6" = "munaxa-control/portal 744765d (run 45167349640): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:885e694f175a4b7b4fd320b96188422f425ebba66fe49eccdc8d67d9fc57e0e7" = "munaxa-control/api 659c8b8 (run 45692524545): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:b871492f32224fabd144f5aeb38aab4c099b88415dd5319c0ddf4d3440a065f9" = "munaxa-control/migrate 659c8b8 (run 45692524545): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:030be8122e190c83eb5d085d55ab823880ee092e26465509f6baa29ec42df2b9" = "munaxa-control/portal 659c8b8 (run 45692524545): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:77607fbfc950e9c7ca1d1e6ca55b8f1652ed6f766eca09820e94a1c5d60feac1" = "munaxa-control/api testing-5c88e86: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:21f116527971e18fecc048fe329f7ac82b18fed7eb03f6362091503ffc7d9392" = "munaxa-control/portal testing-5c88e86: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:febeaca7bb1e58b261677c30cc4aabeec7d00896b40155f89ead903597be073d" = "munaxa-docs/api 9348aab (run 45167367972): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:28e22b96ada6237abef4f53470c1d13723bb70931ae8dfa774df8d536cbb48cd" = "munaxa-docs/web 9348aab (run 45167367972): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:4d00650b9759a64889cf2c95a3c10cb508787737af2d69aff64c23ba56e66ae8" = "munaxa-docs/migrate 9348aab (run 45167367972): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:9f8f474ae77f6655da697dddaa8cd18fec80ab592fa5d45105ed168192bbcedf" = "munaxa-docs/api cec7bcc (run 45692480226): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:b01dd00693778ca361f29e1e14ed31c387e3f8602ebcd6c1a5b6797f8293a061" = "munaxa-docs/web cec7bcc (run 45692480226): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:e174393d907f6202fe8457970ad2997601043033cffe1b01367c316fdf7d3f07" = "munaxa-docs/migrate cec7bcc (run 45692480226): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:62a563cb84a020372ddc3370693c6f8556e16a635641276de949f15ba45dd693" = "munaxa-docs/api testing-75cdcc3 (run 45822198363): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:224bc621630dbc678b76439f6c3398245b2cdc9b2b5f3617c40e9f586a5153ee" = "munaxa-docs/web testing-75cdcc3 (run 45822198363): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:b5afba103ac07e7786ac92df6fc2e7a67941f5e54a53a05d968deec183c8c5c5" = "munaxa-docs/migrate testing-75cdcc3 (run 45822198363): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:2ea322011ab46b4d041ac3c4f35803835f39d1dfa7be282639f81f1485cb6be7" = "munaxa-work/api testing-ad96f98: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:3462ef5486a7e158b0c5188d8b483214e54c32b68a792b35b53bbf3770bf4f3d" = "munaxa-work/api testing-60065ed: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6aee624db2573255b92f487d1e923dd2f3befa1c8266aaab8fac878c10f99517" = "munaxa-work/admin testing-ad96f98: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:ac693b0280c0a82a6923eea417817c70392e204daed3f7669ee13ee47fc1041a" = "munaxa-work/migrate testing-ad96f98: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:a6541698a5f58777c8f91464a1bca47be22669e0d2591845d6b3175693c94d03" = "munaxa-school/api testing-c51dd62: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:b0ed1eff0fd914c04f1d2d5532599d0d9641305d39cab85f4fb49e0f9ef3dbe3" = "munaxa-school/admin testing-c51dd62-nonprod: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:7aa8a73e581dccefacef01875bf4b85aafd3acb21738c3a59e7ba601d1c2e14a" = "munaxa-school/migrate testing-c51dd62: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:39caff7ef9215d827c55b336df368f1736b9727fd18bc38e651e638de94ec597" = "munaxa-school/api testing-5f90e49: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:3d6705e0333d9d66afa18ca60bb6e4c63c6da9f270c9bfceced4cc6ee18e856d" = "munaxa-school/admin testing-5f90e49-nonprod: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:bdb7958a920a30c5e4b84879988a3ccfd1dabef819585f077fa8c08d24014597" = "munaxa-school/migrate testing-5f90e49: D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:769cc60056b3c41f5b51651d1d55d2089f8cde90e2e796f4fff747f652ae4e4c" = "munaxa-identity/api testing-e86abe9 (run 46373816202): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:3065c90619fddb9e9512b689c78793f577b3342d6d4d79d13bbcf87282a626a9" = "munaxa-identity/migrate testing-e86abe9 (run 46373816202): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:fd6fa601e7e36a42c53d58026b60085fb0b78e39758ac37101c3711e9be9055b" = "munaxa-control/api testing-b4733e7 (run 46312804046): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:de9130f11a8146163c3ddc1704bf18bb2be8d90ae4731689f9934a51b291f606" = "munaxa-control/migrate testing-b4733e7 (run 46312804046): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:89fbe7ffef20081844741e441cc535cd728971d4e78465f8e4cd83a4ad925f4c" = "munaxa-control/portal testing-b4733e7 (run 46312804046): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:5774e55e1eca355306742909be1de05d79bfeeeb2dd3eab2e8f7748527d4af83" = "munaxa-docs/api testing-0fdb7af (run 45898656681): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:f76af7ebecb509b0b138bfc2575b82d77ead4f255c4c20fe3d4a001ebde375e5" = "munaxa-docs/web testing-0fdb7af (run 45898656681): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:be45ad728b7792ee82e821f6f95a7af5dba0ab7a9caf7e0b7b0fa22374621daf" = "munaxa-docs/migrate testing-0fdb7af (run 45898656681): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:870b9c112c4ab54d214eff4ca7f031e68a5f9088c3d9b6b9f0cf96ecb29c8121" = "munaxa-work/api testing-b7764d1 (run 46377228617): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:a434bb70e8d53de259e442fbccc99b4c9a39964c7e0a5b39036c2f648d769bad" = "munaxa-work/admin testing-b7764d1 (run 46377228617): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:aa31750479bb036c7806430de6182b96ef6c4185b11298c3fe901799522669c2" = "munaxa-work/migrate testing-b7764d1 (run 46377228617): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:49d06d959b29b1719113635279b1c9b7ca7511198b8a51615f9291f9ba53af58" = "munaxa-school/api testing-d581fd2 (run 46374255220): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:97802a3b5c85001649ee6b63d60ebf01a6590df6e46c0dfd228e85fac2e4aa52" = "munaxa-school/admin testing-d581fd2-nonprod (run 46374255220): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:f5ba23089fdb2f280cd5b786e5ec36212741c41584fc17f65b2f2936c29daca1" = "munaxa-school/migrate testing-d581fd2 (run 46374255220): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:b00b7372d6e705f17faa5929b8e0d19d6471b659883fcd1fafccd7b6f38e6b52" = "munaxa-identity/api testing-b770a4e (run 46420043434): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:47a71abbebc1b7dfef95d9d12f4d316173b20b66c91404bf57fd20d85f381f16" = "munaxa-identity/migrate testing-b770a4e (run 46420043434): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:5691aa7a9fee50d33c514059652ba1ab3208cdcf6cb0e533f40b8ab2ed8ad691" = "munaxa-control/api testing-3fe205f (run 46421561584): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:4160291176fe5bc70d8d6a6a5bc063251e0e710310fd0da36818e145c4f77244" = "munaxa-control/migrate testing-3fe205f (run 46421561584): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:c7edbc9a3e51f8554d7b93502b299d6ee626a2faf864d56ba7d579c9f8b2b985" = "munaxa-control/portal testing-3fe205f (run 46421561584): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:ff8722364227afc8446f04dc96591cc02da652336d6db7b42d9ee94efccb59d3" = "munaxa-work/api testing-346ca8b (run 46421407027): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:c80ca3d422461ae97f7e53132c61ac858ecc75303a2fbc229183022c10182af0" = "munaxa-work/admin testing-346ca8b (run 46421407027): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:45480160eea07234c925056c1056e561fdb0cf210252775dc108e9f6665ac832" = "munaxa-work/migrate testing-346ca8b (run 46421407027): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:bfcc55a68320c414696ae0f8bd2f45fb7e9edea22d6cc2b7c2e47219405cd9f6" = "munaxa-identity/api testing-02e8463 (run 46611666239): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:34e0d9a3d813e7bfcdfeb0a85d99714334797bd72146165c8a7db4e02b6dbd1e" = "munaxa-identity/migrate testing-02e8463 (run 46611666239): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:e1371aeba6c5a3c06fc8845a827bd699acc40af7a893daba70f31b14b0202fd0" = "munaxa-control/api testing-4bdcf7a (run 46569391140): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:ce0cbec22cdefc8d715bb68be3bb6b17da4c4fd7107371a00cc604c92ab1e05d" = "munaxa-control/migrate testing-4bdcf7a (run 46569391140): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:8f5b8d26169840773405ac02e7e45d4e9708d523b0c7e0d9b84d3b0aa3e89029" = "munaxa-control/portal testing-4bdcf7a (run 46569391140): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:5ca41c5687760564e2476fa2d78a88fd8b12d06859bc8e007d9bf02871661411" = "munaxa-docs/api testing-12b6e07 (run 46570276938): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:1ef0a9ec86e53a9e01e6c0423289f32c51db3689929c4278eef77e04634f87ad" = "munaxa-docs/web testing-12b6e07 (run 46570276938): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:0b224ce02da77fecc58639632b00ea788d72e9150a09d610f1c78ddbcfc59ba6" = "munaxa-docs/migrate testing-12b6e07 (run 46570276938): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:88c78d11338044492b2801bf82e70747e61b41dc8ff086c02f217aa241b008b5" = "munaxa-work/api testing-ba47826 (run 46571287700): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:78cbb75055223d44725aa17b24bde7ed36d8019f86087b2489c6c646b03c8635" = "munaxa-work/migrate testing-ba47826 (run 46571287700): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6f4bee3aa3b90cb8fafe78d10fe72e24e2a9f9a2dfe1c3f3806d331d61d06f09" = "munaxa-work/admin testing-ba47826 (run 46571287700): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:d503fbb759210fbb2e9776849324dabf6c95b464adf42fd51ca8f64bfe71042e" = "munaxa-work/api testing-a01a663 (run 46614897876): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:65d3d3b9e6cf4470585aded5d42d98bd7376e752a2494f35e36619d4064a32e1" = "munaxa-work/admin testing-a01a663 (run 46614897876): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:112eb2268fca80c86965bb976d3ea226119020471555cfff64707a83c3d53b24" = "munaxa-school/api testing-7106ec9 (run 46614859437): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:4f215b1e6e1688bfefb39d4419c950863e6d07644e4746f1b8e4f012b9922d6b" = "munaxa-school/admin testing-7106ec9-nonprod (run 46614859437): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:a41c55e467ae26e795bdecf778692e3b7d4bf7a6532ec72b43ca8b28e19d13a3" = "munaxa-school/migrate testing-46940f2 (run 46569731163): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:17bf77be09339057cfd594921b35d495509133d9be4c429525db732d7363a806" = "munaxa-identity/api testing-24f8650 (run 46643625538): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:15353fbbafe3503bf3c51af8a4753d74f22a1e835ff7b7f3e98881b2b5f1cd96" = "munaxa-school/api testing-e587509 (run 46642822432): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:c6b8df0147cbf5e03185b4d4e7015455c5c3f06171d58128d8d63c34856efdf6" = "munaxa-school/admin testing-e587509-nonprod (run 46642822432): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6e7431982263deadf8d30ec8c5ed2e77f1aa09d11eb977da00b5769987dcca82" = "munaxa-work/api testing-e777115 (run 46648182781): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:75e858ddaaf8e12d1fea531e873d534b743e0b7626f9459e1798ed7cf2a371d8" = "munaxa-work/admin testing-e777115 (run 46648182781): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:1cb99628fec9d90d6c4550ee13feb5823b46c7649534f39806029267dc172921" = "munaxa-docs/api testing-4f7cb2e (run 46649624721): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:1cf57420d86e81cd81efdc6f7e2008b38bced22c35982d2960a7f3840c9221f3" = "munaxa-docs/web testing-4f7cb2e (run 46649624721): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:6c36e786398970b605eaf3f2ecde152e5856f59a5a9f7b0090cf522f4468a15f" = "munaxa-school/api testing-87f4936 (run 46668576622): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:bfd3cae55230a7d892c4c623f8d9f293a9a8f9c184e7929d8081701afffed492" = "munaxa-school/admin testing-87f4936-nonprod (run 46668576622): D-SSL OpenSSL 3.5.9 HIGH (retired)"
    "sha256:fa6a7307b59ff0ed0d840b97fe954820b7a72f3dd554054282c624e2fad9ded1" = "munaxa-school/migrate testing-87f4936 (run 46668576622): D-SSL OpenSSL 3.5.9 HIGH (retired)"
  }
}
