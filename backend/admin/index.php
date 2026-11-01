<?php
/**
 * Clarity Executive Enterprise Admin Console
 * Features: Professional Left Sidebar, Live User Monitoring, Active Calls Monitor, and Security Call Transcripts
 */

require_once __DIR__ . '/auth_check.php';
requireAdmin();

$adminName  = $_SESSION['admin_name'] ?? 'System Administrator';
$adminEmail = $_SESSION['admin_email'] ?? 'admin@clarity.com';
?>
<!DOCTYPE html>
<html lang="en" class="dark">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Clarity • Enterprise Admin & Security Monitor</title>
    <script src="https://cdn.tailwindcss.com"></script>
    <link href="https://fonts.googleapis.com/css2?family=Roboto:wght@300;400;500;700;900&display=swap" rel="stylesheet">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <style>
        body { font-family: 'Roboto', sans-serif; }
        @keyframes pulse-ring {
            0% { transform: scale(0.95); opacity: 0.8; }
            50% { transform: scale(1.15); opacity: 0.3; }
            100% { transform: scale(0.95); opacity: 0.8; }
        }
        .pulse-live { animation: pulse-ring 2s infinite ease-in-out; }
        .custom-scroll::-webkit-scrollbar { width: 6px; height: 6px; }
        .custom-scroll::-webkit-scrollbar-track { background: #0b1120; }
        .custom-scroll::-webkit-scrollbar-thumb { background: #1e293b; border-radius: 4px; }
        .custom-scroll::-webkit-scrollbar-thumb:hover { background: #334155; }
    </style>
</head>
<body class="bg-slate-950 text-slate-100 min-h-screen flex selection:bg-emerald-500 selection:text-white">

    <!-- ============================================================== -->
    <!-- 1. EXECUTIVE LEFT SIDEBAR -->
    <!-- ============================================================== -->
    <aside class="w-72 bg-slate-900 border-r border-slate-800 flex flex-col justify-between shrink-0 fixed inset-y-0 left-0 z-40 lg:static">
        <div>
            <!-- Sidebar Header / Logo -->
            <div class="h-20 px-6 flex items-center gap-3 border-b border-slate-800 bg-slate-950/40">
                <div class="w-11 h-11 rounded-xl bg-gradient-to-tr from-emerald-600 to-teal-400 flex items-center justify-center shadow-lg shadow-emerald-500/20 border border-emerald-400/30">
                    <i class="fa-solid fa-shield-halved text-white text-xl"></i>
                </div>
                <div>
                    <div class="flex items-center gap-2">
                        <span class="font-black text-lg tracking-wider text-white">CLARITY</span>
                        <span class="px-1.5 py-0.5 text-[9px] font-black tracking-widest uppercase bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 rounded">PRO</span>
                    </div>
                    <p class="text-[10px] uppercase font-bold tracking-widest text-slate-400">Enterprise Admin</p>
                </div>
            </div>

            <!-- Live Status Indicator Pill -->
            <div class="p-4">
                <div class="bg-slate-950/80 border border-slate-800 rounded-xl p-3 flex items-center justify-between">
                    <div class="flex items-center gap-2.5">
                        <span id="sidebarPulseDot" class="w-2.5 h-2.5 rounded-full bg-emerald-500 pulse-live"></span>
                        <div>
                            <p class="text-[11px] font-bold text-white">Cloud Engine Online</p>
                            <p class="text-[10px] text-slate-400 font-mono">Sync: <span id="syncStatus">Every 4s</span></p>
                        </div>
                    </div>
                    <button onclick="pollLiveData()" title="Poll now" class="p-1.5 text-slate-400 hover:text-white hover:bg-slate-800 rounded-lg transition-colors">
                        <i class="fa-solid fa-arrows-rotate text-xs"></i>
                    </button>
                </div>
            </div>

            <!-- Navigation Menu Items -->
            <nav class="px-3 space-y-1.5">
                <button onclick="switchTab('dashboard')" id="nav-dashboard"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-white bg-emerald-500/15 border border-emerald-500/30">
                    <i class="fa-solid fa-chart-line text-sm w-5 text-emerald-400"></i>
                    <span>Dashboard Overview</span>
                </button>

                <button onclick="switchTab('users')" id="nav-users"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60">
                    <i class="fa-solid fa-users text-sm w-5 text-slate-400"></i>
                    <span>User Presence & Control</span>
                    <span id="navOnlineBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-emerald-500/20 text-emerald-400 border border-emerald-500/30">0 Online</span>
                </button>

                <button onclick="switchTab('calls')" id="nav-calls"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60">
                    <i class="fa-solid fa-video text-sm w-5 text-slate-400"></i>
                    <span>Live Call Monitor</span>
                    <span id="navLiveCallsBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-blue-500/20 text-blue-400 border border-blue-500/30">0</span>
                </button>

                <button onclick="switchTab('transcripts')" id="nav-transcripts"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60">
                    <i class="fa-solid fa-file-shield text-sm w-5 text-slate-400"></i>
                    <span>Security & Call Transcripts</span>
                    <span id="navMessagesBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-purple-500/20 text-purple-400 border border-purple-500/30">Archive</span>
                </button>

                <button onclick="switchTab('history')" id="nav-history"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60">
                    <i class="fa-solid fa-clock-rotate-left text-sm w-5 text-slate-400"></i>
                    <span>Call History & Ledger</span>
                </button>

                <button onclick="switchTab('system')" id="nav-system"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60">
                    <i class="fa-solid fa-server text-sm w-5 text-slate-400"></i>
                    <span>Hostinger System Health</span>
                </button>
            </nav>
        </div>

        <!-- Sidebar Footer / Admin Identity -->
        <div class="p-4 border-t border-slate-800 bg-slate-950/40">
            <div class="flex items-center justify-between">
                <div class="flex items-center gap-3">
                    <div class="w-9 h-9 rounded-full bg-slate-800 border border-slate-700 flex items-center justify-center text-emerald-400 font-bold">
                        <i class="fa-solid fa-user-shield text-sm"></i>
                    </div>
                    <div class="truncate max-w-[130px]">
                        <p class="text-xs font-bold text-white truncate"><?= htmlspecialchars($adminName) ?></p>
                        <p class="text-[10px] text-slate-400 truncate"><?= htmlspecialchars($adminEmail) ?></p>
                    </div>
                </div>
                <a href="logout.php" title="Sign Out" class="p-2 text-slate-400 hover:text-red-400 hover:bg-red-500/10 rounded-lg transition-colors">
                    <i class="fa-solid fa-arrow-right-from-bracket"></i>
                </a>
            </div>
        </div>
    </aside>

    <!-- ============================================================== -->
    <!-- 2. MAIN WORKSPACE / CONTENT AREA -->
    <!-- ============================================================== -->
    <div class="flex-1 flex flex-col min-w-0 overflow-y-auto custom-scroll">

        <!-- Top Status Bar -->
        <header class="h-16 bg-slate-900/60 border-b border-slate-800/80 px-6 flex items-center justify-between sticky top-0 z-30 backdrop-blur-md">
            <div class="flex items-center gap-3">
                <span id="pageTitle" class="text-sm font-black tracking-wider text-white uppercase">Dashboard Overview</span>
                <span class="text-slate-600">•</span>
                <span id="lastUpdated" class="text-xs font-mono text-slate-400">Syncing...</span>
            </div>

            <div class="flex items-center gap-3">
                <div class="flex items-center gap-2 bg-slate-950 px-3 py-1.5 rounded-xl border border-slate-800 text-xs">
                    <span class="text-slate-400 font-medium">Auto-Sync:</span>
                    <button id="toggleRefreshBtn" onclick="toggleAutoRefresh()" class="font-bold text-emerald-400 hover:underline">
                        Active (4s)
                    </button>
                </div>
                <button onclick="pollLiveData()" class="px-3 py-1.5 bg-slate-800 hover:bg-slate-700 text-white rounded-xl text-xs font-bold flex items-center gap-1.5 transition-colors">
                    <i class="fa-solid fa-arrows-rotate"></i> Refresh
                </button>
            </div>
        </header>

        <!-- Main Workspace Content -->
        <main class="p-6 lg:p-8 space-y-8 flex-1">

            <!-- TAB 1: DASHBOARD OVERVIEW -->
            <div id="tab-dashboard" class="tab-content space-y-8">
                <!-- KPI Stat Cards -->
                <section class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
                    <div class="bg-slate-900/70 border border-slate-800 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                        <div class="flex items-center justify-between">
                            <div>
                                <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Online Right Now</p>
                                <h2 id="kpiOnlineUsers" class="text-3xl font-black text-white mt-1">--</h2>
                            </div>
                            <div class="w-12 h-12 rounded-xl bg-emerald-500/15 border border-emerald-500/30 flex items-center justify-center text-emerald-400 text-xl">
                                <i class="fa-solid fa-signal pulse-live"></i>
                            </div>
                        </div>
                        <p id="kpiOnlinePercentage" class="text-[11px] text-emerald-400 mt-3 font-medium flex items-center gap-1.5">
                            <span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> Active users on mobile
                        </p>
                    </div>

                    <div class="bg-slate-900/70 border border-slate-800 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                        <div class="flex items-center justify-between">
                            <div>
                                <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Active Live Calls</p>
                                <h2 id="kpiActiveCalls" class="text-3xl font-black text-white mt-1">--</h2>
                            </div>
                            <div class="w-12 h-12 rounded-xl bg-blue-500/15 border border-blue-500/30 flex items-center justify-center text-blue-400 text-xl">
                                <i class="fa-solid fa-video"></i>
                            </div>
                        </div>
                        <p class="text-[11px] text-blue-400 mt-3 font-medium flex items-center gap-1.5">
                            <span class="w-1.5 h-1.5 rounded-full bg-blue-400"></span> Real-time WebRTC channels
                        </p>
                    </div>

                    <div class="bg-slate-900/70 border border-slate-800 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                        <div class="flex items-center justify-between">
                            <div>
                                <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Total User Accounts</p>
                                <h2 id="kpiTotalUsers" class="text-3xl font-black text-white mt-1">--</h2>
                            </div>
                            <div class="w-12 h-12 rounded-xl bg-indigo-500/15 border border-indigo-500/30 flex items-center justify-center text-indigo-400 text-xl">
                                <i class="fa-solid fa-users"></i>
                            </div>
                        </div>
                        <p id="kpiUserBreakdown" class="text-[11px] text-slate-400 mt-3 font-medium">Loading accounts...</p>
                    </div>

                    <div class="bg-slate-900/70 border border-slate-800 rounded-2xl p-5 relative overflow-hidden backdrop-blur-sm">
                        <div class="flex items-center justify-between">
                            <div>
                                <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Platform Revenue</p>
                                <h2 id="kpiRevenue" class="text-3xl font-black text-white mt-1">--</h2>
                            </div>
                            <div class="w-12 h-12 rounded-xl bg-amber-500/15 border border-amber-500/30 flex items-center justify-center text-amber-400 text-xl">
                                <i class="fa-solid fa-indian-rupee-sign"></i>
                            </div>
                        </div>
                        <p id="kpiCallsMinutes" class="text-[11px] text-slate-400 mt-3 font-medium">Loading session totals...</p>
                    </div>
                </section>

                <!-- Active Calls Quick Preview -->
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                        <div class="flex items-center gap-3">
                            <span class="w-3 h-3 rounded-full bg-blue-500 pulse-live"></span>
                            <h3 class="font-bold text-white text-sm uppercase tracking-wider">Active Live Calls in Progress</h3>
                        </div>
                        <button onclick="switchTab('calls')" class="text-xs text-emerald-400 hover:underline font-bold">
                            View All Calls →
                        </button>
                    </div>
                    <div id="activeCallsContainer" class="p-6">
                        <!-- Populated by JS -->
                    </div>
                </section>

                <!-- Security Transcripts Quick Preview -->
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                        <div class="flex items-center gap-3">
                            <i class="fa-solid fa-shield-cat text-purple-400"></i>
                            <h3 class="font-bold text-white text-sm uppercase tracking-wider">Recent In-Call Security Transcripts</h3>
                        </div>
                        <button onclick="switchTab('transcripts')" class="text-xs text-purple-400 hover:underline font-bold">
                            Open Audit Ledger →
                        </button>
                    </div>
                    <div id="dashboardTranscriptsContainer" class="p-6">
                        <!-- Populated by JS -->
                    </div>
                </section>
            </div>

            <!-- TAB 2: USER PRESENCE & CONTROL -->
            <div id="tab-users" class="tab-content hidden space-y-6">
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="p-6 border-b border-slate-800 space-y-4">
                        <div class="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                            <div>
                                <h3 class="font-bold text-white text-lg flex items-center gap-2">
                                    <i class="fa-solid fa-user-check text-emerald-400"></i> User Accounts & Live Status Control
                                </h3>
                                <p class="text-xs text-slate-400 mt-0.5">Toggle online status, check registered push device tokens, and manage users</p>
                            </div>
                            <div class="text-xs font-mono text-slate-400 bg-slate-950 px-3 py-1.5 rounded-lg border border-slate-800">
                                Matching: <span id="filteredCount" class="text-white font-bold">0</span> users
                            </div>
                        </div>

                        <!-- Filters -->
                        <div class="grid grid-cols-1 sm:grid-cols-3 gap-3">
                            <div class="relative">
                                <span class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none text-slate-500 text-xs">
                                    <i class="fa-solid fa-magnifying-glass"></i>
                                </span>
                                <input type="text" id="searchInput" oninput="renderUsersTable()" placeholder="Search by name, email, title..."
                                       class="w-full pl-9 pr-3 py-2 bg-slate-950 border border-slate-800 rounded-xl text-xs text-white placeholder-slate-500 focus:outline-none focus:border-emerald-500 transition-colors">
                            </div>

                            <select id="roleFilter" onchange="renderUsersTable()"
                                    class="bg-slate-950 border border-slate-800 rounded-xl px-3 py-2 text-xs text-white focus:outline-none focus:border-emerald-500">
                                <option value="all">All Roles (Consultants & Clients)</option>
                                <option value="consultant">Consultants / Advisors Only</option>
                                <option value="client">Clients Only</option>
                                <option value="admin">Administrators</option>
                            </select>

                            <select id="statusFilter" onchange="renderUsersTable()"
                                    class="bg-slate-950 border border-slate-800 rounded-xl px-3 py-2 text-xs text-white focus:outline-none focus:border-emerald-500">
                                <option value="all">All Statuses</option>
                                <option value="online">🟢 Online Only</option>
                                <option value="offline">⚪ Offline Only</option>
                            </select>
                        </div>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-950 text-slate-400 font-bold uppercase tracking-wider text-[11px] border-b border-slate-800">
                                <tr>
                                    <th class="py-3.5 px-6">User</th>
                                    <th class="py-3.5 px-4">Role & Specialization</th>
                                    <th class="py-3.5 px-4">Live Status</th>
                                    <th class="py-3.5 px-4">Hourly Rate</th>
                                    <th class="py-3.5 px-4">FCM Push Device</th>
                                    <th class="py-3.5 px-4">Last Activity</th>
                                    <th class="py-3.5 px-6 text-right">Admin Action</th>
                                </tr>
                            </thead>
                            <tbody id="usersTableBody" class="divide-y divide-slate-800/60">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- TAB 3: LIVE CALL MONITOR -->
            <div id="tab-calls" class="tab-content hidden space-y-6">
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                        <div>
                            <h3 class="font-bold text-white text-lg flex items-center gap-2">
                                <i class="fa-solid fa-video text-blue-400"></i> Active WebRTC Calls in Progress
                            </h3>
                            <p class="text-xs text-slate-400 mt-0.5">Real-time incoming ringing and active peer connections with remote termination switch</p>
                        </div>
                    </div>
                    <div id="fullActiveCallsContainer" class="p-6">
                        <!-- Populated by JS -->
                    </div>
                </section>
            </div>

            <!-- TAB 4: SECURITY & CALL TRANSCRIPTS (NEW) -->
            <div id="tab-transcripts" class="tab-content hidden space-y-6">
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="p-6 border-b border-slate-800 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                        <div>
                            <h3 class="font-bold text-white text-lg flex items-center gap-2">
                                <i class="fa-solid fa-shield-halved text-purple-400"></i> In-Call Security Messages & Transcripts
                            </h3>
                            <p class="text-xs text-slate-400 mt-0.5">Permanent compliance archive of all in-call chats, consultations notes, and messages</p>
                        </div>
                        <div class="relative w-full sm:w-72">
                            <span class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none text-slate-500 text-xs">
                                <i class="fa-solid fa-magnifying-glass"></i>
                            </span>
                            <input type="text" id="transcriptSearch" oninput="loadTranscripts(this.value)" placeholder="Search within call messages..."
                                   class="w-full pl-9 pr-3 py-2 bg-slate-950 border border-slate-800 rounded-xl text-xs text-white placeholder-slate-500 focus:outline-none focus:border-purple-500 transition-colors">
                        </div>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-950 text-slate-400 font-bold uppercase tracking-wider text-[11px] border-b border-slate-800">
                                <tr>
                                    <th class="py-3.5 px-6">Room ID</th>
                                    <th class="py-3.5 px-4">Client (Caller)</th>
                                    <th class="py-3.5 px-4">Advisor (Receiver)</th>
                                    <th class="py-3.5 px-4">Messages</th>
                                    <th class="py-3.5 px-4">Latest In-Call Message</th>
                                    <th class="py-3.5 px-4">Date & Time</th>
                                    <th class="py-3.5 px-6 text-right">Security Audit</th>
                                </tr>
                            </thead>
                            <tbody id="transcriptsTableBody" class="divide-y divide-slate-800/60">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- TAB 5: HISTORICAL CALL LOGS -->
            <div id="tab-history" class="tab-content hidden space-y-6">
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl overflow-hidden shadow-xl">
                    <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between">
                        <h3 class="font-bold text-white text-lg flex items-center gap-2">
                            <i class="fa-solid fa-clock-rotate-left text-indigo-400"></i> Historical Call Sessions Ledger
                        </h3>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-950 text-slate-400 font-bold uppercase tracking-wider text-[11px] border-b border-slate-800">
                                <tr>
                                    <th class="py-3 px-6">Room ID</th>
                                    <th class="py-3 px-4">Caller</th>
                                    <th class="py-3 px-4">Receiver</th>
                                    <th class="py-3 px-4">Call Type</th>
                                    <th class="py-3 px-4">Duration</th>
                                    <th class="py-3 px-4">Total Cost (₹)</th>
                                    <th class="py-3 px-4">Status</th>
                                    <th class="py-3 px-6 text-right">Timestamp</th>
                                </tr>
                            </thead>
                            <tbody id="recentCallsBody" class="divide-y divide-slate-800/60">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- TAB 6: SYSTEM HEALTH & DIAGNOSTICS -->
            <div id="tab-system" class="tab-content hidden space-y-6">
                <section class="bg-slate-900/70 border border-slate-800 rounded-2xl p-6 space-y-6 shadow-xl">
                    <h3 class="font-bold text-white text-lg flex items-center gap-2">
                        <i class="fa-solid fa-server text-emerald-400"></i> Hostinger Cloud Architecture Status
                    </h3>

                    <div class="grid grid-cols-1 md:grid-cols-3 gap-4">
                        <div class="bg-slate-950 p-4 rounded-xl border border-slate-800">
                            <p class="text-xs text-slate-400 uppercase font-bold">Database Server</p>
                            <p class="text-base font-bold text-emerald-400 mt-1">MariaDB / MySQL Online</p>
                            <p class="text-xs text-slate-500 mt-1 font-mono">u527601478_clarity</p>
                        </div>
                        <div class="bg-slate-950 p-4 rounded-xl border border-slate-800">
                            <p class="text-xs text-slate-400 uppercase font-bold">PHP Runtime</p>
                            <p class="text-base font-bold text-white mt-1"><?= phpversion() ?></p>
                            <p class="text-xs text-slate-500 mt-1 font-mono">PDO, OpenSSL, cURL</p>
                        </div>
                        <div class="bg-slate-950 p-4 rounded-xl border border-slate-800">
                            <p class="text-xs text-slate-400 uppercase font-bold">WebRTC STUN Cluster</p>
                            <p class="text-base font-bold text-blue-400 mt-1">Google STUN L1-L2 Active</p>
                            <p class="text-xs text-slate-500 mt-1 font-mono">stun.l.google.com:19302</p>
                        </div>
                    </div>
                </section>
            </div>

        </main>
    </div>

    <!-- ============================================================== -->
    <!-- 3. TRANSCRIPT INSPECTION MODAL -->
    <!-- ============================================================== -->
    <div id="transcriptModal" class="fixed inset-0 z-50 bg-black/80 backdrop-blur-sm hidden flex items-center justify-center p-4">
        <div class="bg-slate-900 border border-slate-800 rounded-2xl max-w-2xl w-full max-h-[85vh] flex flex-col shadow-2xl overflow-hidden">
            <!-- Modal Header -->
            <div class="px-6 py-4 border-b border-slate-800 flex items-center justify-between bg-slate-950/70">
                <div>
                    <h4 class="font-bold text-white text-base flex items-center gap-2">
                        <i class="fa-solid fa-file-shield text-purple-400"></i> Call Security Transcript Audit
                    </h4>
                    <p id="modalRoomId" class="text-xs font-mono text-slate-400 mt-0.5">room_xxx</p>
                </div>
                <div class="flex items-center gap-2">
                    <button onclick="window.print()" class="px-3 py-1 bg-slate-800 hover:bg-slate-700 text-xs font-bold rounded-lg text-slate-300">
                        <i class="fa-solid fa-print mr-1"></i> Print / Export
                    </button>
                    <button onclick="closeTranscriptModal()" class="p-2 text-slate-400 hover:text-white rounded-lg">
                        <i class="fa-solid fa-xmark text-lg"></i>
                    </button>
                </div>
            </div>

            <!-- Call Summary Bar inside Modal -->
            <div id="modalCallHeader" class="bg-slate-950/40 px-6 py-3 border-b border-slate-800 flex items-center justify-between text-xs">
                <!-- Injected via JS -->
            </div>

            <!-- Messages Conversation Body -->
            <div id="modalMessagesBody" class="p-6 overflow-y-auto space-y-4 flex-1 custom-scroll bg-slate-950/20">
                <!-- Injected via JS -->
            </div>

            <!-- Modal Footer -->
            <div class="px-6 py-3 border-t border-slate-800 bg-slate-950/70 text-right">
                <button onclick="closeTranscriptModal()" class="px-4 py-2 bg-slate-800 hover:bg-slate-700 text-white font-bold rounded-xl text-xs">
                    Close Audit Window
                </button>
            </div>
        </div>
    </div>

    <!-- Toast Notification Container -->
    <div id="toastContainer" class="fixed bottom-5 right-5 z-50 space-y-2 pointer-events-none"></div>

    <!-- ============================================================== -->
    <!-- 4. JAVASCRIPT CONTROLLER -->
    <!-- ============================================================== -->
    <script>
        let isAutoRefresh = true;
        let pollTimer = null;
        let allUsersData = [];

        function switchTab(tabId) {
            document.querySelectorAll('.tab-content').forEach(el => el.classList.add('hidden'));
            document.querySelectorAll('.nav-btn').forEach(btn => {
                btn.className = 'nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-slate-400 hover:text-white hover:bg-slate-800/60';
            });

            const activeTab = document.getElementById('tab-' + tabId);
            const activeNav = document.getElementById('nav-' + tabId);

            if (activeTab) activeTab.classList.remove('hidden');
            if (activeNav) {
                activeNav.className = 'nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-white bg-emerald-500/15 border border-emerald-500/30';
            }

            const titles = {
                dashboard: 'Dashboard Overview',
                users: 'User Presence & Controls',
                calls: 'Real-Time WebRTC Call Monitor',
                transcripts: 'Security & Call Transcripts Archive',
                history: 'Call History Ledger',
                system: 'System Health & Diagnostics'
            };
            document.getElementById('pageTitle').textContent = titles[tabId] || 'Admin Console';

            if (tabId === 'transcripts') {
                loadTranscripts();
            }
        }

        async function pollLiveData() {
            try {
                const response = await fetch('api.php?action=live_stats');
                if (!response.ok) return;
                const data = await response.json();

                if (data.success) {
                    updateKPIs(data.summary);
                    renderActiveCalls(data.active_calls);
                    allUsersData = data.users || [];
                    renderUsersTable();
                    renderRecentCalls(data.recent_calls);

                    document.getElementById('lastUpdated').textContent = 'Synced at ' + new Date().toLocaleTimeString();
                }
            } catch (err) {
                console.error("Poll error:", err);
            }
        }

        function updateKPIs(summary) {
            document.getElementById('kpiOnlineUsers').textContent = summary.online_users;
            document.getElementById('kpiActiveCalls').textContent = summary.active_calls_count;
            document.getElementById('kpiTotalUsers').textContent = summary.total_users;
            document.getElementById('kpiRevenue').textContent = '₹' + summary.lifetime_revenue.toLocaleString('en-IN', {maximumFractionDigits: 0});

            const pct = summary.total_users > 0 ? Math.round((summary.online_users / summary.total_users) * 100) : 0;
            document.getElementById('kpiOnlinePercentage').innerHTML = `<span class="w-1.5 h-1.5 rounded-full bg-emerald-400"></span> ${pct}% of total users online now`;

            document.getElementById('kpiUserBreakdown').textContent = `${summary.total_consultants} Advisors • ${summary.total_clients} Clients`;
            document.getElementById('kpiCallsMinutes').textContent = `${summary.lifetime_calls} calls • ${summary.lifetime_minutes} mins total`;

            document.getElementById('navOnlineBadge').textContent = `${summary.online_users} Online`;
            document.getElementById('navLiveCallsBadge').textContent = summary.active_calls_count;
            if (summary.total_messages) {
                document.getElementById('navMessagesBadge').textContent = `${summary.total_messages} Saved`;
            }
        }

        function renderActiveCalls(calls) {
            const containers = [
                document.getElementById('activeCallsContainer'),
                document.getElementById('fullActiveCallsContainer')
            ];

            containers.forEach(container => {
                if (!container) return;

                if (!calls || calls.length === 0) {
                    container.innerHTML = `
                        <div class="text-center py-8 text-slate-500 text-xs">
                            <i class="fa-solid fa-headset text-2xl mb-2 text-slate-600"></i>
                            <p>No active calls right now. Monitoring incoming WebRTC sessions live...</p>
                        </div>`;
                    return;
                }

                let html = '<div class="grid grid-cols-1 md:grid-cols-2 gap-4">';
                calls.forEach(call => {
                    const isRinging = call.status === 'ringing';
                    const statusBadge = isRinging
                        ? `<span class="px-2.5 py-1 text-[10px] font-black uppercase bg-amber-500/20 text-amber-400 border border-amber-500/30 rounded-md pulse-live"><i class="fa-solid fa-phone-volume mr-1"></i> Ringing</span>`
                        : `<span class="px-2.5 py-1 text-[10px] font-black uppercase bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 rounded-md pulse-live"><i class="fa-solid fa-record-vinyl mr-1"></i> In Call</span>`;

                    html += `
                        <div class="bg-slate-950/70 border border-slate-800 rounded-xl p-4 flex flex-col justify-between">
                            <div>
                                <div class="flex items-center justify-between mb-3">
                                    <span class="font-mono text-[11px] text-slate-400">${call.room_id}</span>
                                    ${statusBadge}
                                </div>
                                <div class="flex items-center justify-between py-2">
                                    <div class="flex items-center gap-3">
                                        <img src="${call.caller_avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=100'}" class="w-9 h-9 rounded-full object-cover border border-slate-700">
                                        <div>
                                            <p class="font-bold text-white text-xs">${call.caller_name || 'Client'}</p>
                                            <p class="text-[10px] text-slate-400">Caller (${call.caller_role})</p>
                                        </div>
                                    </div>
                                    <div class="text-slate-600 px-2"><i class="fa-solid fa-arrow-right"></i></div>
                                    <div class="flex items-center gap-3 text-right">
                                        <div>
                                            <p class="font-bold text-white text-xs">${call.receiver_name || 'Advisor'}</p>
                                            <p class="text-[10px] text-slate-400">₹${call.receiver_rate || 0}/hr</p>
                                        </div>
                                        <img src="${call.receiver_avatar || 'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?w=100'}" class="w-9 h-9 rounded-full object-cover border border-slate-700">
                                    </div>
                                </div>
                            </div>
                            <div class="mt-3 pt-3 border-t border-slate-800 flex items-center justify-between">
                                <span class="text-[11px] text-slate-400"><i class="fa-solid fa-video text-blue-400 mr-1"></i> ${call.call_type.toUpperCase()} Call</span>
                                <button onclick="terminateCall('${call.room_id}')" class="px-3 py-1 bg-red-500/20 hover:bg-red-500/30 text-red-400 border border-red-500/30 rounded-lg text-xs font-bold transition-colors">
                                    <i class="fa-solid fa-phone-slash mr-1"></i> Kill Call
                                </button>
                            </div>
                        </div>`;
                });
                html += '</div>';
                container.innerHTML = html;
            });
        }

        function renderUsersTable() {
            const query = (document.getElementById('searchInput')?.value || '').toLowerCase();
            const role = document.getElementById('roleFilter')?.value || 'all';
            const status = document.getElementById('statusFilter')?.value || 'all';

            const filtered = allUsersData.filter(u => {
                const matchQ = (u.name || '').toLowerCase().includes(query) ||
                               (u.email || '').toLowerCase().includes(query) ||
                               (u.title || '').toLowerCase().includes(query);
                const matchR = role === 'all' || u.role === role;
                const matchS = status === 'all' || (status === 'online' && u.is_online == 1) || (status === 'offline' && u.is_online == 0);
                return matchQ && matchR && matchS;
            });

            const countEl = document.getElementById('filteredCount');
            if (countEl) countEl.textContent = filtered.length;

            const tbody = document.getElementById('usersTableBody');
            if (!tbody) return;

            if (filtered.length === 0) {
                tbody.innerHTML = `<tr><td colspan="7" class="py-8 text-center text-slate-500">No users match filter criteria.</td></tr>`;
                return;
            }

            let html = '';
            filtered.forEach(u => {
                const isOnline = u.is_online == 1;
                const roleBadge = u.role === 'consultant'
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-emerald-500/15 text-emerald-400 border border-emerald-500/30">Advisor</span>`
                    : u.role === 'admin'
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-purple-500/15 text-purple-400 border border-purple-500/30">Admin</span>`
                    : `<span class="px-2 py-0.5 rounded text-[10px] font-extrabold uppercase bg-blue-500/15 text-blue-400 border border-blue-500/30">Client</span>`;

                const fcmBadge = u.device_token && u.device_token.length > 5
                    ? `<span class="text-emerald-400 font-bold inline-flex items-center gap-1"><i class="fa-solid fa-circle-check"></i> Connected</span>`
                    : `<span class="text-slate-500 font-medium inline-flex items-center gap-1"><i class="fa-solid fa-circle-xmark"></i> None</span>`;

                html += `
                    <tr class="hover:bg-slate-900/40 transition-colors">
                        <td class="py-3 px-6">
                            <div class="flex items-center gap-3">
                                <div class="relative">
                                    <img src="${u.avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=100'}" class="w-8 h-8 rounded-full object-cover border border-slate-700">
                                    <span class="absolute bottom-0 right-0 w-2.5 h-2.5 rounded-full ${isOnline ? 'bg-emerald-500 border border-slate-950' : 'bg-slate-600'}"></span>
                                </div>
                                <div>
                                    <p class="font-bold text-white text-xs">${u.name}</p>
                                    <p class="text-[10px] text-slate-400">${u.email}</p>
                                </div>
                            </div>
                        </td>
                        <td class="py-3 px-4">
                            ${roleBadge}
                            <p class="text-[10px] text-slate-400 mt-1 truncate max-w-[160px]">${u.title || (u.category ? '★ ' + u.category : 'Standard User')}</p>
                        </td>
                        <td class="py-3 px-4">
                            <button onclick="toggleUserOnline(${u.id}, ${isOnline ? 0 : 1})" title="Click to override status"
                                    class="inline-flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-bold border transition-all ${
                                        isOnline 
                                            ? 'bg-emerald-500/15 text-emerald-400 border-emerald-500/30 hover:bg-emerald-500/25' 
                                            : 'bg-slate-800 text-slate-400 border-slate-700 hover:bg-slate-700'
                                    }">
                                <span class="w-2 h-2 rounded-full ${isOnline ? 'bg-emerald-400 pulse-live' : 'bg-slate-500'}"></span>
                                ${isOnline ? 'Online' : 'Offline'}
                            </button>
                        </td>
                        <td class="py-3 px-4 font-mono font-bold text-slate-200">
                            ${u.role === 'consultant' ? '₹' + parseFloat(u.hourly_rate).toFixed(0) + '/hr' : '—'}
                        </td>
                        <td class="py-3 px-4">${fcmBadge}</td>
                        <td class="py-3 px-4 text-slate-400 text-[11px]">${u.updated_at ? u.updated_at.substring(0, 16) : 'Recently'}</td>
                        <td class="py-3 px-6 text-right">
                            <button onclick="deleteUser(${u.id}, '${u.name.replace("'", "\\'")}')" class="p-1.5 text-slate-500 hover:text-red-400 transition-colors" title="Delete Account">
                                <i class="fa-solid fa-trash-can"></i>
                            </button>
                        </td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        async function loadTranscripts(searchQuery = '') {
            try {
                const url = 'api.php?action=transcripts' + (searchQuery ? '&search=' + encodeURIComponent(searchQuery) : '');
                const res = await fetch(url);
                const data = await res.json();

                const tbody = document.getElementById('transcriptsTableBody');
                const quickContainer = document.getElementById('dashboardTranscriptsContainer');

                if (!data.success || !data.transcripts || data.transcripts.length === 0) {
                    const emptyHtml = `<div class="text-center py-6 text-slate-500 text-xs">No in-call transcripts saved yet. During video calls, any message or note sent is automatically archived here.</div>`;
                    if (tbody) tbody.innerHTML = `<tr><td colspan="7" class="py-8 text-center text-slate-500">No security transcripts recorded.</td></tr>`;
                    if (quickContainer) quickContainer.innerHTML = emptyHtml;
                    return;
                }

                // Render Table in Transcripts Tab
                let tableHtml = '';
                data.transcripts.forEach(t => {
                    tableHtml += `
                        <tr class="hover:bg-slate-900/40">
                            <td class="py-3 px-6 font-mono text-slate-300 font-bold">${t.room_id}</td>
                            <td class="py-3 px-4 font-bold text-white">${t.caller_name || 'Client'}</td>
                            <td class="py-3 px-4 text-slate-300">${t.receiver_name || 'Advisor'}</td>
                            <td class="py-3 px-4">
                                <span class="px-2 py-0.5 rounded text-[10px] font-black bg-purple-500/20 text-purple-400 border border-purple-500/30">
                                    ${t.message_count} msgs
                                </span>
                            </td>
                            <td class="py-3 px-4 text-slate-400 max-w-[200px] truncate italic">"${t.snippet || '...'}"</td>
                            <td class="py-3 px-4 text-slate-400 text-[11px] font-mono">${t.last_message_at}</td>
                            <td class="py-3 px-6 text-right">
                                <button onclick="viewTranscriptDetail('${t.room_id}')" class="px-3 py-1 bg-purple-600/20 hover:bg-purple-600/30 text-purple-300 border border-purple-500/30 rounded-lg text-xs font-bold transition-colors">
                                    <i class="fa-solid fa-eye mr-1"></i> Audit Transcript
                                </button>
                            </td>
                        </tr>`;
                });
                if (tbody) tbody.innerHTML = tableHtml;

                // Render Preview in Dashboard
                if (quickContainer) {
                    let quickHtml = '<div class="space-y-3">';
                    data.transcripts.slice(0, 3).forEach(t => {
                        quickHtml += `
                            <div class="bg-slate-950 p-4 rounded-xl border border-slate-800 flex items-center justify-between">
                                <div class="flex items-center gap-3">
                                    <div class="w-8 h-8 rounded-lg bg-purple-500/20 text-purple-400 flex items-center justify-center font-bold text-xs">
                                        <i class="fa-solid fa-message"></i>
                                    </div>
                                    <div>
                                        <p class="text-xs font-bold text-white">${t.caller_name || 'Client'} ↔ ${t.receiver_name || 'Advisor'} (${t.message_count} messages)</p>
                                        <p class="text-[11px] text-slate-400 italic truncate max-w-md">"${t.snippet || ''}"</p>
                                    </div>
                                </div>
                                <button onclick="viewTranscriptDetail('${t.room_id}')" class="px-3 py-1 bg-purple-500/15 hover:bg-purple-500/25 text-purple-400 border border-purple-500/30 rounded-lg text-xs font-bold">
                                    Audit
                                </button>
                            </div>`;
                    });
                    quickHtml += '</div>';
                    quickContainer.innerHTML = quickHtml;
                }
            } catch (e) {
                console.error("Transcripts error:", e);
            }
        }

        async function viewTranscriptDetail(roomId) {
            try {
                const res = await fetch(`api.php?action=transcript_detail&room_id=${encodeURIComponent(roomId)}`);
                const data = await res.json();

                if (!data.success) {
                    showToast(data.message || 'Error loading transcript', 'error');
                    return;
                }

                document.getElementById('modalRoomId').textContent = `Room ID: ${roomId}`;
                const call = data.call || {};
                const messages = data.messages || [];

                document.getElementById('modalCallHeader').innerHTML = `
                    <div class="flex items-center gap-2">
                        <span class="text-slate-400">Caller:</span> <strong class="text-white">${call.caller_name || 'Client'}</strong>
                        <span class="text-slate-600">|</span>
                        <span class="text-slate-400">Advisor:</span> <strong class="text-emerald-400">${call.receiver_name || 'Advisor'}</strong>
                    </div>
                    <div>
                        <span class="px-2 py-0.5 rounded text-[10px] font-bold uppercase bg-slate-800 text-slate-300">
                            Status: ${call.status || 'Archived'} (${call.duration_seconds || 0}s)
                        </span>
                    </div>`;

                const body = document.getElementById('modalMessagesBody');
                if (messages.length === 0) {
                    body.innerHTML = `<div class="text-center py-8 text-slate-500">No messages found for this call room.</div>`;
                } else {
                    let msgHtml = '';
                    messages.forEach(m => {
                        const isClient = m.sender_role === 'client';
                        const bubbleBg = isClient ? 'bg-slate-800 border-slate-700 text-slate-200' : 'bg-emerald-950/70 border-emerald-800 text-emerald-100';
                        const roleColor = isClient ? 'text-blue-400' : 'text-emerald-400';

                        msgHtml += `
                            <div class="flex items-start gap-3">
                                <img src="${m.sender_avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=80'}" class="w-8 h-8 rounded-full object-cover border border-slate-700 shrink-0 mt-0.5">
                                <div class="flex-1">
                                    <div class="flex items-center gap-2 mb-1">
                                        <span class="font-bold text-xs text-white">${m.sender_name || 'Participant'}</span>
                                        <span class="text-[10px] font-bold uppercase ${roleColor}">[${m.sender_role}]</span>
                                        <span class="text-[10px] text-slate-500 font-mono">${m.created_at}</span>
                                    </div>
                                    <div class="p-3 rounded-xl border text-xs leading-relaxed ${bubbleBg}">
                                        ${m.message}
                                    </div>
                                </div>
                            </div>`;
                    });
                    body.innerHTML = msgHtml;
                }

                document.getElementById('transcriptModal').classList.remove('hidden');
            } catch (e) {
                showToast("Failed to fetch transcript details", "error");
            }
        }

        function closeTranscriptModal() {
            document.getElementById('transcriptModal').classList.add('hidden');
        }

        function renderRecentCalls(calls) {
            const tbody = document.getElementById('recentCallsBody');
            if (!tbody) return;

            if (!calls || calls.length === 0) {
                tbody.innerHTML = `<tr><td colspan="8" class="py-6 text-center text-slate-500 text-xs">No historical call records found.</td></tr>`;
                return;
            }

            let html = '';
            calls.forEach(c => {
                let statusColor = 'bg-slate-800 text-slate-400 border-slate-700';
                if (c.status === 'ended') statusColor = 'bg-emerald-500/10 text-emerald-400 border-emerald-500/30';
                if (c.status === 'rejected') statusColor = 'bg-red-500/10 text-red-400 border-red-500/30';
                if (c.status === 'ringing') statusColor = 'bg-amber-500/10 text-amber-400 border-amber-500/30';

                html += `
                    <tr class="hover:bg-slate-900/40">
                        <td class="py-2.5 px-6 font-mono text-slate-400 text-[11px]">${c.room_id}</td>
                        <td class="py-2.5 px-4 font-bold text-white">${c.caller_name || 'Client #' + c.caller_id}</td>
                        <td class="py-2.5 px-4 text-slate-300">${c.receiver_name || 'Advisor #' + c.receiver_id}</td>
                        <td class="py-2.5 px-4 uppercase text-[10px] font-bold text-slate-400">${c.call_type}</td>
                        <td class="py-2.5 px-4 text-slate-300">${c.duration_seconds > 0 ? Math.round(c.duration_seconds/60) + 'm ' + (c.duration_seconds%60) + 's' : '0s'}</td>
                        <td class="py-2.5 px-4 font-bold text-emerald-400">₹${parseFloat(c.total_cost || 0).toFixed(0)}</td>
                        <td class="py-2.5 px-4"><span class="px-2 py-0.5 rounded text-[10px] font-bold border uppercase ${statusColor}">${c.status}</span></td>
                        <td class="py-2.5 px-6 text-right text-slate-400 font-mono text-[11px]">${c.created_at || '—'}</td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        async function toggleUserOnline(userId, newStatus) {
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'toggle_online', user_id: userId, is_online: newStatus })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to update status", 'error');
            }
        }

        async function terminateCall(roomId) {
            if (!confirm(`Are you sure you want to terminate call session ${roomId}?`)) return;
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'terminate_call', room_id: roomId })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to terminate call", 'error');
            }
        }

        async function deleteUser(userId, userName) {
            if (!confirm(`Delete user "${userName}" (ID: ${userId})? This will remove all their call history.`)) return;
            try {
                const res = await fetch('api.php', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ action: 'delete_user', user_id: userId })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(data.message, 'success');
                    pollLiveData();
                } else {
                    showToast(data.message, 'error');
                }
            } catch (e) {
                showToast("Failed to delete user", 'error');
            }
        }

        function toggleAutoRefresh() {
            isAutoRefresh = !isAutoRefresh;
            const btn = document.getElementById('toggleRefreshBtn');
            const dot = document.getElementById('sidebarPulseDot');
            const status = document.getElementById('syncStatus');

            if (isAutoRefresh) {
                btn.textContent = 'Active (4s)';
                dot.className = 'w-2.5 h-2.5 rounded-full bg-emerald-500 pulse-live';
                status.textContent = 'Every 4s';
                pollTimer = setInterval(pollLiveData, 4000);
            } else {
                btn.textContent = 'Paused';
                dot.className = 'w-2.5 h-2.5 rounded-full bg-slate-500';
                status.textContent = 'Paused';
                clearInterval(pollTimer);
            }
        }

        function showToast(message, type = 'info') {
            const container = document.getElementById('toastContainer');
            const toast = document.createElement('div');
            const bg = type === 'success' ? 'bg-emerald-600 text-white border-emerald-400' : 'bg-red-600 text-white border-red-400';
            toast.className = `p-3 rounded-xl border shadow-xl text-xs font-bold transition-all transform duration-300 pointer-events-auto flex items-center gap-2 ${bg}`;
            toast.innerHTML = `<i class="fa-solid fa-circle-info"></i> <span>${message}</span>`;
            container.appendChild(toast);
            setTimeout(() => {
                toast.style.opacity = '0';
                setTimeout(() => toast.remove(), 300);
            }, 3000);
        }

        // Init
        pollLiveData();
        pollTimer = setInterval(pollLiveData, 4000);
        loadTranscripts();
    </script>
</body>
</html>
