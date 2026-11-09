package com.warsay.high

import org.junit.Assert.*
import org.junit.Test

/** JVM unit tests for STRICT detection rules (fakes only — no Android runtime). */
class StrictDetectTest {

    private class MemFs(
        private val files: MutableMap<String, String> = HashMap(),
        private val dirs: MutableMap<String, List<String>> = HashMap(),
        private val ports: MutableSet<Int> = HashSet(),
    ) : StrictDetect.Fs {
        fun put(path: String, content: String = "") { files[path] = content }
        fun putDir(path: String, names: List<String>) { dirs[path] = names }
        fun openPort(port: Int) { ports.add(port) }
        override fun exists(path: String) = files.containsKey(path) || dirs.containsKey(path)
        override fun readText(path: String, max: Int) = files[path]?.take(max)
        override fun listNames(path: String) = dirs[path] ?: emptyList()
        override fun portOpen(host: String, port: Int, timeoutMs: Int) = ports.contains(port)
    }

    private class MemApps(private val list: List<Pair<String, String>>) : StrictDetect.Apps {
        override fun installed() = list
    }

    private fun cleanBuild(dataDir: String = "/data/user/0/com.four.student") = StrictDetect.BuildBits(
        tags = "release-keys",
        fingerprint = "samsung/a14/a14:14/UP1A/A145FXX:user/release-keys",
        model = "SM-A145F",
        hardware = "exynos850",
        product = "a14xxx",
        manufacturer = "samsung",
        brand = "samsung",
        device = "a14",
        board = "exynos850",
        dataDir = dataDir,
    )

    @Test
    fun decodePackageList_containsMagiskAndMtManager() {
        val pkgs = StrictDetect.knownPackages()
        assertTrue(pkgs.contains("com.topjohnwu.magisk"))
        assertTrue(pkgs.contains("bin.mt.plus"))
        assertTrue(pkgs.contains("com.gmail.heagoo.apkeditor"))
        assertTrue(pkgs.contains("com.chelpus.lackypatch"))
        assertTrue(pkgs.size >= 60)
    }

    @Test
    fun cleanSamsungPhone_notBlocked() {
        val r = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild())
        assertFalse(r.blocked)
        assertFalse(r.rooted)
        assertFalse(r.hook)
        assertFalse(r.emulator)
        assertTrue(r.riskyApps.isEmpty())
    }

    @Test
    fun suBinary_flagsRoot() {
        val fs = MemFs().also { it.put("/system/xbin/su") }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.rooted)
        assertTrue(r.blocked)
        assertTrue(r.reasons.any { it.startsWith("root:path") })
    }

    @Test
    fun magiskMount_flagsRoot() {
        val fs = MemFs().also {
            it.put("/proc/self/mounts", "/dev/block/magisk /sbin/.magisk/mirror/system ext4 ro 0 0\n")
        }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.rooted)
        assertTrue(r.reasons.any { it.contains("magisk") })
    }

    @Test
    fun testKeys_aloneIsNotRoot_1_0_6() {
        // stock budget ROMs (Tecno / Itel / MTK) ship test-keys: must not block a normal phone
        val r = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild().copy(tags = "test-keys"))
        assertFalse(r.rooted)
        assertFalse(r.blocked)
    }

    @Test
    fun insecureProps_aloneAreNotRoot_butCountWithSu() {
        val props = mapOf("ro.debuggable" to "1", "ro.secure" to "0")
        val alone = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild().copy(props = props))
        assertFalse(alone.rooted)
        val fs = MemFs().also { it.put("/system/xbin/su") }
        val withSu = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild().copy(props = props))
        assertTrue(withSu.rooted)
        assertTrue(withSu.reasons.contains("root:insecure-build"))
        val clean = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild())
        assertFalse(clean.rooted)
    }

    @Test
    fun glibThreadNames_areNotFrida() {
        val fs = MemFs().also {
            it.putDir("/proc/self/task", listOf("1", "2"))
            it.put("/proc/self/task/2/comm", "gmain")
        }
        assertFalse(StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild()).hook)
    }

    @Test
    fun genericNoNameRom_singleWeakSignal_isNotEmulator() {
        val r = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild().copy(fingerprint = "generic/x6/x6:11/RP1A/1:user/release-keys"))
        assertFalse(r.emulator)
    }

    @Test
    fun adoptableStorage_isNotVirtualContainer() {
        val r = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild(dataDir = "/mnt/expand/1234-abcd/user/0/com.four.student"))
        assertFalse(r.virtual)
        assertFalse(r.blocked)
    }

    @Test
    fun fridaMaps_flagsHook() {
        val fs = MemFs().also {
            it.put("/proc/self/maps", "7a000000-7a100000 r-xp 00000000 00:00 0 /data/local/tmp/frida-agent-64.so\n")
        }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.hook)
        assertTrue(r.blocked)
    }

    @Test
    fun fridaPort_flagsHook() {
        val fs = MemFs().also { it.openPort(27042) }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.hook)
        assertTrue(r.reasons.contains("hook:frida-port"))
    }

    @Test
    fun gumJsThread_flagsHook() {
        val fs = MemFs().also {
            it.putDir("/proc/self/task", listOf("1", "2"))
            it.put("/proc/self/task/2/comm", "gum-js-loop")
        }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.hook)
    }

    @Test
    fun emulatorFingerprint_flagsEmulator() {
        val r = StrictDetect.scan(
            MemFs(), MemApps(emptyList()),
            cleanBuild().copy(fingerprint = "google/sdk_gphone64_arm64/emu64a:14/UE1A/123:user/dev-keys", hardware = "ranchu", product = "sdk_gphone64_arm64"),
        )
        assertTrue(r.emulator)
        assertTrue(r.blocked)
    }

    @Test
    fun mtManager_listedAsRisky() {
        val apps = MemApps(listOf("bin.mt.plus" to "MT Manager"))
        val r = StrictDetect.scan(MemFs(), apps, cleanBuild())
        assertEquals(1, r.riskyApps.size)
        assertEquals("bin.mt.plus", r.riskyApps[0].first)
        assertTrue(r.blocked)
    }

    @Test
    fun luckyPatcherByLabel_listedAsRisky() {
        val apps = MemApps(listOf("com.random.xyz123abc" to "Lucky Patcher"))
        val r = StrictDetect.scan(MemFs(), apps, cleanBuild())
        assertEquals(1, r.riskyApps.size)
        assertTrue(r.blocked)
    }

    @Test
    fun parallelSpaceDataDir_flagsVirtual() {
        val r = StrictDetect.scan(
            MemFs(), MemApps(emptyList()),
            cleanBuild(dataDir = "/data/data/com.lbe.parallel.intl/parallel_intl/0/com.four.student"),
        )
        assertTrue(r.virtual)
        assertTrue(r.blocked)
    }

    @Test
    fun stockTecnoXiaomiPaths_notVirtual() {
        for (dir in listOf(
            "/data/user/0/com.four.student",
            "/data/data/com.four.student",
            "/data/user/10/com.four.student", // work profile — allowed
        )) {
            val r = StrictDetect.scan(MemFs(), MemApps(emptyList()), cleanBuild(dataDir = dir))
            assertFalse("dir=$dir", r.virtual)
            assertFalse("dir=$dir", r.blocked)
        }
    }

    @Test
    fun writableSystem_flagsRoot() {
        val fs = MemFs().also {
            it.put("/proc/self/mounts", "/dev/block/dm-0 /system ext4 rw,seclabel 0 0\n")
        }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), cleanBuild())
        assertTrue(r.rooted)
    }

    // ── 1.0.9 / 1.2.1: clone apps allowed when merely installed, blocked when we run inside one ──────────

    private val P = "com.four.student"
    private fun runBuild(
        dataDir: String = "/data/user/0/$P",
        filesDir: String = "/data/user/0/$P/files",
        sourceDir: String = "/data/app/~~Ab3-x_Q==/$P-Zk9-Lm_w==/base.apk",
        uid: List<String>? = listOf(P),
        name: String? = P,
        pkgName: String = P,
    ) = cleanBuild(dataDir).copy(packageName = pkgName, filesDir = filesDir, sourceDir = sourceDir, uidPackages = uid, nameForUid = name)

    private val NORMAL_MAPS = """
        7a00000000-7a00100000 r-xp 00000000 fd:05 1234   /data/app/~~Ab3==/$P-Zk9==/lib/arm64/libapp.so
        7a00200000-7a00300000 r--p 00000000 fd:05 1235   /data/app/~~Ab3==/$P-Zk9==/base.apk
        7a00400000-7a00500000 r-xp 00000000 fd:05 1236   /data/app/~~Q1==/com.google.android.trichromelibrary_6312-Ww==/base.apk
        7a00600000-7a00700000 r--p 00000000 fd:05 1237   /data/user_de/0/com.google.android.gms/app_chimera/m/00000a1/dl-Fonts.apk
        7a00800000-7a00900000 rw-p 00000000 fd:05 1238   /data/user/0/$P/app_flutter/flutter_assets.bin
        7a00a00000-7a00b00000 r-xp 00000000 07:30 40     /apex/com.android.art/lib64/libart.so
        7a00c00000-7a00d00000 rw-p 00000000 00:00 0      [anon:dalvik-main space]
        7a00e00000-7a00f00000 r-xp 00000000 fd:00 99     /system/lib64/libc.so
    """.trimIndent()

    @Test
    fun clonerPackages_noLongerBlockWhenOnlyInstalled() {
        val pkgs = StrictDetect.knownPackages()
        for (c in listOf("com.lbe.parallel.intl", "com.lbe.parallel", "com.parallel.space.lite", "com.excelliance.multiaccounts",
            "com.excelliance.kxqp", "info.cloneapp.mochat.includer", "com.cloneapp.parallelspace.dualspace", "com.wx.multy")) {
            assertFalse(c, pkgs.contains(c))
        }
        val apps = MemApps(listOf("com.lbe.parallel.intl" to "Parallel Space", "com.excelliance.multiaccounts" to "Multiple Accounts",
            "com.ludashi.dualspace" to "Dual Space"))
        val fs = MemFs().also { it.put("/proc/self/maps", NORMAL_MAPS); it.put("/proc/self/cmdline", "$P\u0000") }
        val r = StrictDetect.scan(fs, apps, runBuild())
        assertTrue(r.riskyApps.isEmpty())
        assertFalse(r.reasons.toString(), r.virtual)
        assertFalse(r.reasons.toString(), r.blocked)
    }

    @Test
    fun otherToolsStillBlockWhenInstalled() {
        for ((p, l) in listOf("bin.mt.plus" to "MT Manager", "com.gmail.heagoo.apkeditor" to "APK Editor", "com.chelpus.lackypatch" to "Lucky Patcher",
            "com.topjohnwu.magisk" to "Magisk", "org.lsposed.manager" to "LSPosed", "com.applisto.appcloner" to "App Cloner",
            "com.vphonegaga.titan" to "VPhoneGaga", "com.random.q" to "Lucky Patcher")) {
            val r = StrictDetect.scan(MemFs(), MemApps(listOf(p to l)), runBuild())
            assertTrue(p, r.blocked)
            assertEquals(p, 1, r.riskyApps.size)
        }
    }

    @Test
    fun normalPhone_realUsersAndProfiles_notVirtual() {
        for (u in listOf(0, 10, 11, 95, 150, 999)) {
            val fs = MemFs().also { it.put("/proc/self/maps", NORMAL_MAPS.replace("/data/user/0/", "/data/user/$u/")); it.put("/proc/self/cmdline", "$P\u0000\u0000") }
            val b = runBuild(dataDir = "/data/user/$u/$P", filesDir = "/data/user/$u/$P/files")
            val r = StrictDetect.scan(fs, MemApps(emptyList()), b)
            assertFalse("user $u ${r.reasons}", r.virtual)
            assertFalse("user $u", r.blocked)
        }
        // /data/data alias, adoptable storage, Android 5-10 apk path, sub-process name
        val r2 = StrictDetect.scan(MemFs().also { it.put("/proc/self/cmdline", "$P:remote\u0000") }, MemApps(emptyList()),
            runBuild(dataDir = "/data/data/$P", filesDir = "/data/data/$P/files", sourceDir = "/data/app/$P-1/base.apk"))
        assertFalse(r2.reasons.toString(), r2.blocked)
        val r3 = StrictDetect.scan(MemFs(), MemApps(emptyList()),
            runBuild(dataDir = "/mnt/expand/1a2b-3c/user/0/$P", filesDir = "/mnt/expand/1a2b-3c/user/0/$P/files",
                sourceDir = "/mnt/expand/1a2b-3c/app/~~x==/$P-y==/base.apk"))
        assertFalse(r3.reasons.toString(), r3.blocked)
    }

    @Test
    fun pureHelpers() {
        assertTrue(StrictDetect.dataDirOk("/data/user/0/$P", P))
        assertTrue(StrictDetect.dataDirOk("/data/user/10/$P/", P))
        assertFalse(StrictDetect.dataDirOk("/data/user/0/com.lbe.parallel.intl/parallel_intl/0/$P", P))
        assertFalse(StrictDetect.dataDirOk("/data/user/0/com.ludashi.dualspace/virtual/data/user/0/$P", P))
        assertFalse(StrictDetect.dataDirOk("/data/user/0/$P.clone", P))
        assertFalse(StrictDetect.dataDirOk("/data/user/0/com.excelliance.kxqp/gameplugins/$P", P))
        assertTrue(StrictDetect.filesDirOk("/data/data/$P/files", P))
        assertFalse(StrictDetect.filesDirOk("/data/data/com.lbe.parallel.intl/parallel_intl/0/$P/files", P))
        assertTrue(StrictDetect.sourceDirOk("/data/app/~~a-b==/$P-c-d==/base.apk", P))
        assertFalse(StrictDetect.sourceDirOk("/data/data/com.lbe.parallel.intl/parallel_intl/app/$P/base.apk", P))
        assertFalse(StrictDetect.sourceDirOk("/data/app/~~a==/com.lbe.parallel.intl-b==/base.apk", P))
        assertTrue(StrictDetect.cmdlineOk("$P\u0000", P))
        assertTrue(StrictDetect.cmdlineOk("", P))
        assertFalse(StrictDetect.cmdlineOk("com.lbe.parallel.intl:p0\u0000", P))
        assertEquals(emptyList<String>(), StrictDetect.mapsFindings(NORMAL_MAPS, P))
        assertTrue(StrictDetect.mapPaths("7a-7b r-xp 00000000 00:00 0   /system/lib/x y.so\n").single() == "/system/lib/x y.so")
    }

    @Test
    fun insideParallelSpace_eachSignalAloneBlocks() {
        val host = "com.lbe.parallel.intl"
        val nested = "/data/user/0/$host/parallel_intl/0/$P"
        val cases = mapOf(
            "datadir" to (MemFs() to runBuild(dataDir = nested, filesDir = "/data/user/0/$P/files")),
            "filesdir" to (MemFs() to runBuild(filesDir = "$nested/files")),
            "sourcedir" to (MemFs() to runBuild(sourceDir = "/data/user/0/$host/parallel_intl/app/$P/base.apk")),
            "uid-pkgs" to (MemFs() to runBuild(uid = listOf(host))),
            "uid-name" to (MemFs() to runBuild(name = "$host:u0a245")),
            "pkg-name" to (MemFs() to runBuild(pkgName = "$P.clone1")),
            "cmdline" to (MemFs().also { it.put("/proc/self/cmdline", "$host:p0\u0000") } to runBuild()),
            "maps-host-apk" to (MemFs().also { it.put("/proc/self/maps", NORMAL_MAPS + "\n7b-7c r--p 00000000 fd:05 77   /data/app/~~z==/$host-k==/base.apk") } to runBuild()),
            "maps-va-lib" to (MemFs().also { it.put("/proc/self/maps", NORMAL_MAPS + "\n7b-7c r-xp 00000000 fd:05 77   /data/app/~~z==/io.x.y-k==/lib/arm64/libva-native.so") } to runBuild()),
            "maps-nested" to (MemFs().also { it.put("/proc/self/maps", NORMAL_MAPS + "\n7b-7c r-xp 00000000 fd:05 77   /data/user/0/com.unknown.cloner/v/app/$P/lib/libapp.so") } to runBuild()),
        )
        for ((name, c) in cases) {
            val r = StrictDetect.scan(c.first, MemApps(emptyList()), c.second)
            assertTrue("$name ${r.reasons}", r.virtual)
            assertTrue(name, r.blocked)
            assertTrue(name, r.reasons.any { it.startsWith("virtual:") })
        }
    }

    @Test
    fun mapsBeyond256k_stillScannedForFrida() {
        val big = StringBuilder()
        while (big.length < 600_000) big.append("7a00000000-7a00100000 r-xp 00000000 fd:00 99     /system/lib64/libc.so\n")
        big.append("7b-7c r-xp 00000000 00:00 0 /data/local/tmp/re.frida.server/frida-agent-64.so\n")
        val fs = MemFs().also { it.put("/proc/self/maps", big.toString()) }
        val r = StrictDetect.scan(fs, MemApps(emptyList()), runBuild())
        assertTrue(r.hook)
    }
}
