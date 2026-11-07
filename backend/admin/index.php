<?php
/**
 * Clarity Executive Enterprise Admin Console - Light Mode Edition
 * Features: Professional Left Sidebar, Live User Monitoring, Active Calls Monitor, and Security Call Transcripts
 */

require_once __DIR__ . '/auth_check.php';
requireAdmin();

$adminName  = $_SESSION['admin_name'] ?? 'System Administrator';
$adminEmail = $_SESSION['admin_email'] ?? '';
?>
<!DOCTYPE html>
<html lang="en">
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
        .custom-scroll::-webkit-scrollbar-track { background: #F1F5F9; }
        .custom-scroll::-webkit-scrollbar-thumb { background: #CBD5E1; border-radius: 4px; }
        .custom-scroll::-webkit-scrollbar-thumb:hover { background: #94A3B8; }
    </style>
</head>
<body class="bg-slate-50 text-slate-800 min-h-screen flex selection:bg-indigo-500 selection:text-white">

    <!-- ============================================================== -->
    <!-- 1. EXECUTIVE LEFT SIDEBAR (LIGHT MODE) -->
    <!-- ============================================================== -->
    <aside class="w-72 bg-white border-r border-slate-200/90 flex flex-col justify-between shrink-0 fixed inset-y-0 left-0 z-40 lg:static shadow-sm">
        <div>
            <!-- Sidebar Header / Logo -->
            <div class="h-20 px-6 flex items-center gap-3 border-b border-slate-100 bg-white">
                <div class="w-11 h-11 rounded-xl bg-gradient-to-tr from-indigo-600 to-indigo-500 flex items-center justify-center shadow-lg shadow-indigo-500/20 border border-indigo-400/30">
                    <i class="fa-solid fa-tower-broadcast text-white text-xl"></i>
                </div>
                <div>
                    <div class="flex items-center gap-2">
                        <span class="font-black text-lg tracking-wider text-slate-900">CLARITY</span>
                        <span class="px-1.5 py-0.5 text-[9px] font-black tracking-widest uppercase bg-indigo-50 text-indigo-700 border border-indigo-200 rounded">OPS</span>
                    </div>
                    <p class="text-[10px] uppercase font-bold tracking-widest text-slate-400">Enterprise Admin</p>
                </div>
            </div>

            <!-- Live Status Indicator Pill -->
            <div class="p-4">
                <div class="bg-slate-50 border border-slate-200/80 rounded-xl p-3 flex items-center justify-between">
                    <div class="flex items-center gap-2.5">
                        <span class="relative flex h-3 w-3">
                            <span class="pulse-live absolute inline-flex h-full w-full rounded-full bg-emerald-400 opacity-75"></span>
                            <span class="relative inline-flex rounded-full h-3 w-3 bg-emerald-500"></span>
                        </span>
                        <div>
                            <p class="text-xs font-bold text-slate-800">Heartbeat Live</p>
                            <p class="text-[10px] text-slate-500">Auto-refresh (3s)</p>
                        </div>
                    </div>
                    <span id="headerClock" class="font-mono text-[11px] font-bold text-indigo-600 bg-indigo-50 px-2 py-0.5 rounded border border-indigo-100">--:--:--</span>
                </div>
            </div>

            <!-- Navigation Menu Items -->
            <nav class="px-3 space-y-1">
                <button onclick="switchTab('dashboard')" id="nav-dashboard"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-indigo-700 bg-indigo-50 border border-indigo-200/70 shadow-sm">
                    <i class="fa-solid fa-chart-line text-sm w-5 text-indigo-600"></i>
                    <span>Dashboard Overview</span>
                </button>

                <button onclick="switchTab('users')" id="nav-users"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-users text-sm w-5 text-slate-500"></i>
                    <span>User Presence & Control</span>
                    <span id="navOnlineBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-emerald-100 text-emerald-700 border border-emerald-200">0 Online</span>
                </button>

                <button onclick="switchTab('calls')" id="nav-calls"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-video text-sm w-5 text-slate-500"></i>
                    <span>Live Call Monitor</span>
                    <span id="navLiveCallsBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-blue-100 text-blue-700 border border-blue-200">0</span>
                </button>

                <button onclick="switchTab('transcripts')" id="nav-transcripts"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-file-shield text-sm w-5 text-slate-500"></i>
                    <span>Security & Call Transcripts</span>
                    <span id="navMessagesBadge" class="ml-auto px-2 py-0.5 text-[10px] font-black rounded-full bg-purple-100 text-purple-700 border border-purple-200">Archive</span>
                </button>

                <button onclick="switchTab('history')" id="nav-history"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-clock-rotate-left text-sm w-5 text-slate-500"></i>
                    <span>Call History & Ledger</span>
                </button>

                <button onclick="switchTab('system')" id="nav-system"
                        class="nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-server text-sm w-5 text-slate-500"></i>
                    <span>System Diagnostics</span>
                </button>

                <a href="consultants.php"
                   class="w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-user-tie text-sm w-5 text-slate-500"></i>
                    <span>Consultants</span>
                </a>

                <a href="payouts.php"
                   class="w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-money-bill-transfer text-sm w-5 text-slate-500"></i>
                    <span>Payouts</span>
                </a>

                <a href="settings.php"
                   class="w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-key text-sm w-5 text-slate-500"></i>
                    <span>API Keys</span>
                </a>

                <a href="change_password.php"
                   class="w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100">
                    <i class="fa-solid fa-lock text-sm w-5 text-slate-500"></i>
                    <span>Change Password</span>
                </a>

                <!-- Direct Link to Swagger API Documentation -->
                <div class="pt-2">
                    <a href="../swagger/index.php" target="_blank"
                       class="w-full flex items-center gap-3.5 px-4 py-2.5 rounded-xl text-xs font-semibold text-slate-600 hover:text-indigo-600 hover:bg-indigo-50 border border-dashed border-slate-300 transition-colors">
                        <i class="fa-solid fa-book-bookmark text-sm w-5 text-indigo-500"></i>
                        <span>Interactive API Docs</span>
                        <i class="fa-solid fa-arrow-up-right-from-square ml-auto text-[10px] text-slate-400"></i>
                    </a>
                </div>
            </nav>
        </div>

        <!-- Sidebar Footer / Admin Identity -->
        <div class="p-4 border-t border-slate-200 bg-slate-50">
            <div class="flex items-center justify-between">
                <div class="flex items-center gap-3">
                    <div class="w-9 h-9 rounded-full bg-indigo-100 border border-indigo-200 flex items-center justify-center text-indigo-600 font-bold">
                        <i class="fa-solid fa-user-shield text-sm"></i>
                    </div>
                    <div class="truncate max-w-[130px]">
                        <p class="text-xs font-bold text-slate-900 truncate"><?= htmlspecialchars($adminName) ?></p>
                        <p class="text-[10px] text-slate-500 truncate"><?= htmlspecialchars($adminEmail) ?></p>
                    </div>
                </div>
                <a href="logout.php" title="Sign Out" class="p-2 text-slate-400 hover:text-red-600 hover:bg-red-50 rounded-lg transition-colors">
                    <i class="fa-solid fa-arrow-right-from-bracket"></i>
                </a>
            </div>
        </div>
    </aside>

    <!-- ============================================================== -->
    <!-- 2. MAIN WORKSPACE / CONTENT AREA -->
    <!-- ============================================================== -->
    <div class="flex-1 flex flex-col min-w-0 overflow-y-auto custom-scroll">

        <!-- Top Header Bar -->
        <header class="h-20 bg-white border-b border-slate-200 px-8 flex items-center justify-between shrink-0 sticky top-0 z-30 shadow-sm">
            <div class="flex items-center gap-3">
                <h2 id="currentTabTitle" class="text-xl font-black text-slate-900">Dashboard Overview</h2>
                <span class="h-4 w-px bg-slate-300"></span>
                <span class="text-xs text-slate-500 font-medium">Clarity Consultation Infrastructure v1.2</span>
            </div>

            <div class="flex items-center gap-3">
                <button onclick="refreshData(true)" class="flex items-center gap-2 px-3.5 py-1.5 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold border border-slate-200 transition-colors">
                    <i class="fa-solid fa-arrows-rotate text-indigo-600" id="refreshIcon"></i>
                    <span>Refresh</span>
                </button>
                <div class="flex items-center gap-2 px-3 py-1.5 rounded-lg bg-emerald-50 border border-emerald-200 text-emerald-700 text-xs font-bold">
                    <span class="w-2 h-2 rounded-full bg-emerald-500 animate-pulse"></span>
                    <span>Hostinger MariaDB Active</span>
                </div>
            </div>
        </header>

        <!-- Main Body Container -->
        <main class="p-8 space-y-8 flex-1">

            <!-- ========================================================== -->
            <!-- TAB 1: EXECUTIVE KPI DASHBOARD -->
            <!-- ========================================================== -->
            <div id="tab-dashboard" class="tab-content space-y-8">
                <!-- 5 Metrics Cards -->
                <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-5 gap-5">
                    <!-- 1. Total Registered Clients -->
                    <div class="bg-white border border-slate-200 rounded-2xl p-5 shadow-sm hover:shadow transition-shadow">
                        <div class="flex items-center justify-between text-slate-500 mb-3">
                            <span class="text-xs font-bold uppercase tracking-wider">Clients</span>
                            <div class="w-8 h-8 rounded-lg bg-blue-50 text-blue-600 flex items-center justify-center font-bold">
                                <i class="fa-solid fa-user"></i>
                            </div>
                        </div>
                        <h3 id="statClients" class="text-2xl font-black text-slate-900">0</h3>
                        <p class="text-[11px] text-slate-500 mt-1">Registered consultation clients</p>
                    </div>

                    <!-- 2. Active Consultants -->
                    <div class="bg-white border border-slate-200 rounded-2xl p-5 shadow-sm hover:shadow transition-shadow">
                        <div class="flex items-center justify-between text-slate-500 mb-3">
                            <span class="text-xs font-bold uppercase tracking-wider">Advisors</span>
                            <div class="w-8 h-8 rounded-lg bg-teal-50 text-teal-600 flex items-center justify-center font-bold">
                                <i class="fa-solid fa-user-doctor"></i>
                            </div>
                        </div>
                        <h3 id="statConsultants" class="text-2xl font-black text-slate-900">0</h3>
                        <p class="text-[11px] text-slate-500 mt-1">Verified specialist advisors</p>
                    </div>

                    <!-- 3. Realtime Online Right Now -->
                    <div class="bg-white border border-emerald-200 rounded-2xl p-5 shadow-sm hover:shadow transition-shadow bg-emerald-50/30">
                        <div class="flex items-center justify-between text-slate-500 mb-3">
                            <span class="text-xs font-bold uppercase tracking-wider text-emerald-700">Online Now</span>
                            <div class="w-8 h-8 rounded-lg bg-emerald-100 text-emerald-600 flex items-center justify-center font-bold">
                                <i class="fa-solid fa-wifi"></i>
                            </div>
                        </div>
                        <h3 id="statOnline" class="text-2xl font-black text-emerald-700">0</h3>
                        <p class="text-[11px] text-emerald-600 mt-1 font-semibold">Available for consultations</p>
                    </div>

                    <!-- 4. Active In-Flight Calls -->
                    <div class="bg-white border border-indigo-200 rounded-2xl p-5 shadow-sm hover:shadow transition-shadow bg-indigo-50/30">
                        <div class="flex items-center justify-between text-slate-500 mb-3">
                            <span class="text-xs font-bold uppercase tracking-wider text-indigo-700">In-Flight Calls</span>
                            <div class="w-8 h-8 rounded-lg bg-indigo-100 text-indigo-600 flex items-center justify-center font-bold">
                                <i class="fa-solid fa-headset"></i>
                            </div>
                        </div>
                        <h3 id="statActiveCalls" class="text-2xl font-black text-indigo-700">0</h3>
                        <p class="text-[11px] text-indigo-600 mt-1 font-semibold">Live WebRTC consultations</p>
                    </div>

                    <!-- 5. In-Call Transcripts Recorded -->
                    <div class="bg-white border border-purple-200 rounded-2xl p-5 shadow-sm hover:shadow transition-shadow bg-purple-50/30">
                        <div class="flex items-center justify-between text-slate-500 mb-3">
                            <span class="text-xs font-bold uppercase tracking-wider text-purple-700">Transcripts</span>
                            <div class="w-8 h-8 rounded-lg bg-purple-100 text-purple-600 flex items-center justify-center font-bold">
                                <i class="fa-solid fa-shield-halved"></i>
                            </div>
                        </div>
                        <h3 id="statMessages" class="text-2xl font-black text-purple-700">0</h3>
                        <p class="text-[11px] text-purple-600 mt-1 font-semibold">Audit messages recorded</p>
                    </div>
                </div>

                <!-- Live Calls & Transcripts Quick Grids -->
                <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
                    <!-- Live Active Calls Widget -->
                    <section class="bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
                        <div class="flex items-center justify-between mb-4 pb-3 border-b border-slate-100">
                            <h3 class="font-bold text-slate-900 text-base flex items-center gap-2">
                                <i class="fa-solid fa-circle-dot text-indigo-600 animate-pulse"></i> In-Flight Consultations
                            </h3>
                            <button onclick="switchTab('calls')" class="text-xs text-indigo-600 hover:underline font-bold">
                                Full Monitor <i class="fa-solid fa-arrow-right ml-1"></i>
                            </button>
                        </div>
                        <div id="dashboardLiveCallsContainer" class="space-y-3">
                            <!-- Injected by JS -->
                        </div>
                    </section>

                    <!-- Recent Transcripts Widget -->
                    <section class="bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
                        <div class="flex items-center justify-between mb-4 pb-3 border-b border-slate-100">
                            <h3 class="font-bold text-slate-900 text-base flex items-center gap-2">
                                <i class="fa-solid fa-shield-halved text-purple-600"></i> Security Transcripts Log
                            </h3>
                            <button onclick="switchTab('transcripts')" class="text-xs text-purple-600 hover:underline font-bold">
                                Audit All <i class="fa-solid fa-arrow-right ml-1"></i>
                            </button>
                        </div>
                        <div id="dashboardTranscriptsContainer" class="space-y-3">
                            <!-- Injected by JS -->
                        </div>
                    </section>
                </div>
            </div>

            <!-- ========================================================== -->
            <!-- TAB 2: USER PRESENCE & CONTROL -->
            <!-- ========================================================== -->
            <div id="tab-users" class="tab-content hidden space-y-6">
                <section class="bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
                    <div class="p-6 border-b border-slate-100 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                        <div class="flex items-center gap-2">
                            <button onclick="filterUsers('all')" id="btnFilterAll" class="px-3 py-1.5 rounded-lg text-xs font-bold bg-indigo-600 text-white">All Users</button>
                            <button onclick="filterUsers('client')" id="btnFilterClient" class="px-3 py-1.5 rounded-lg text-xs font-bold bg-slate-100 hover:bg-slate-200 text-slate-700">Clients</button>
                            <button onclick="filterUsers('consultant')" id="btnFilterConsultant" class="px-3 py-1.5 rounded-lg text-xs font-bold bg-slate-100 hover:bg-slate-200 text-slate-700">Advisors</button>
                            <button onclick="filterUsers('online')" id="btnFilterOnline" class="px-3 py-1.5 rounded-lg text-xs font-bold bg-slate-100 hover:bg-slate-200 text-slate-700">Online Only</button>
                        </div>
                        <div class="relative w-full sm:w-64">
                            <span class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none text-slate-400 text-xs">
                                <i class="fa-solid fa-magnifying-glass"></i>
                            </span>
                            <input type="text" id="userSearch" oninput="applyUserFilters()" placeholder="Search by name, email, role..."
                                   class="w-full pl-9 pr-3 py-2 bg-slate-50 border border-slate-200 rounded-xl text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-indigo-600 transition-colors">
                        </div>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-50 text-slate-500 font-bold uppercase tracking-wider text-[11px] border-b border-slate-200">
                                <tr>
                                    <th class="py-3.5 px-6">User</th>
                                    <th class="py-3.5 px-4">Role</th>
                                    <th class="py-3.5 px-4">Category / Title</th>
                                    <th class="py-3.5 px-4">Rate (₹/hr)</th>
                                    <th class="py-3.5 px-4">Status & Presence</th>
                                    <th class="py-3.5 px-6 text-right">Actions</th>
                                </tr>
                            </thead>
                            <tbody id="usersTableBody" class="divide-y divide-slate-100">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- ========================================================== -->
            <!-- TAB 3: LIVE CALL MONITOR -->
            <!-- ========================================================== -->
            <div id="tab-calls" class="tab-content hidden space-y-6">
                <section class="bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
                    <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
                        <h3 class="font-bold text-slate-900 text-base flex items-center gap-2">
                            <i class="fa-solid fa-tower-broadcast text-indigo-600"></i> Active Live Consultations
                        </h3>
                        <span class="text-xs text-slate-500">Auto-updating realtime stream</span>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-50 text-slate-500 font-bold uppercase tracking-wider text-[11px] border-b border-slate-200">
                                <tr>
                                    <th class="py-3.5 px-6">Room ID</th>
                                    <th class="py-3.5 px-4">Type</th>
                                    <th class="py-3.5 px-4">Client (Caller)</th>
                                    <th class="py-3.5 px-4">Advisor (Receiver)</th>
                                    <th class="py-3.5 px-4">Status</th>
                                    <th class="py-3.5 px-4">Duration</th>
                                    <th class="py-3.5 px-6 text-right">Emergency Control</th>
                                </tr>
                            </thead>
                            <tbody id="liveCallsTableBody" class="divide-y divide-slate-100">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- ========================================================== -->
            <!-- TAB 4: SECURITY & CALL TRANSCRIPTS ARCHIVE -->
            <!-- ========================================================== -->
            <div id="tab-transcripts" class="tab-content hidden space-y-6">
                <section class="bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
                    <div class="p-6 border-b border-slate-100 flex flex-col sm:flex-row sm:items-center justify-between gap-4">
                        <div>
                            <h3 class="font-bold text-slate-900 text-lg flex items-center gap-2">
                                <i class="fa-solid fa-shield-halved text-purple-600"></i> In-Call Security Messages & Transcripts
                            </h3>
                            <p class="text-xs text-slate-500 mt-0.5">Permanent compliance archive of all in-call chats, voice consultation notes, and security text</p>
                        </div>
                        <div class="flex items-center gap-3">
                            <!-- Audio vs Video Filter -->
                            <div class="flex items-center bg-slate-100 rounded-xl p-1 border border-slate-200 text-xs font-bold">
                                <button onclick="setTranscriptTypeFilter('')" id="typeFilterAll" class="px-3 py-1 rounded-lg bg-white shadow-sm text-slate-900">All</button>
                                <button onclick="setTranscriptTypeFilter('audio')" id="typeFilterAudio" class="px-3 py-1 rounded-lg text-slate-600 hover:text-slate-900">🎙️ Audio</button>
                                <button onclick="setTranscriptTypeFilter('video')" id="typeFilterVideo" class="px-3 py-1 rounded-lg text-slate-600 hover:text-slate-900">📹 Video</button>
                            </div>

                            <div class="relative w-full sm:w-64">
                                <span class="absolute inset-y-0 left-0 flex items-center pl-3 pointer-events-none text-slate-400 text-xs">
                                    <i class="fa-solid fa-magnifying-glass"></i>
                                </span>
                                <input type="text" id="transcriptSearch" oninput="loadTranscripts(this.value)" placeholder="Search transcripts..."
                                       class="w-full pl-9 pr-3 py-2 bg-slate-50 border border-slate-200 rounded-xl text-xs text-slate-900 placeholder-slate-400 focus:outline-none focus:border-purple-600 transition-colors">
                            </div>
                        </div>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-50 text-slate-500 font-bold uppercase tracking-wider text-[11px] border-b border-slate-200">
                                <tr>
                                    <th class="py-3.5 px-6">Room ID</th>
                                    <th class="py-3.5 px-4">Type</th>
                                    <th class="py-3.5 px-4">Client (Caller)</th>
                                    <th class="py-3.5 px-4">Advisor (Receiver)</th>
                                    <th class="py-3.5 px-4">Messages</th>
                                    <th class="py-3.5 px-4">Latest In-Call Message</th>
                                    <th class="py-3.5 px-4">Date & Time</th>
                                    <th class="py-3.5 px-6 text-right">Security Audit</th>
                                </tr>
                            </thead>
                            <tbody id="transcriptsTableBody" class="divide-y divide-slate-100">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- ========================================================== -->
            <!-- TAB 5: HISTORICAL CALL LOGS -->
            <!-- ========================================================== -->
            <div id="tab-history" class="tab-content hidden space-y-6">
                <section class="bg-white border border-slate-200 rounded-2xl overflow-hidden shadow-sm">
                    <div class="px-6 py-4 border-b border-slate-100 flex items-center justify-between">
                        <h3 class="font-bold text-slate-900 text-base flex items-center gap-2">
                            <i class="fa-solid fa-clock-rotate-left text-indigo-600"></i> Historical Call Sessions Ledger
                        </h3>
                        <span class="text-xs text-slate-500">Permanent financial & duration records</span>
                    </div>

                    <div class="overflow-x-auto">
                        <table class="w-full text-left text-xs">
                            <thead class="bg-slate-50 text-slate-500 font-bold uppercase tracking-wider text-[11px] border-b border-slate-200">
                                <tr>
                                    <th class="py-3.5 px-6">Room ID</th>
                                    <th class="py-3.5 px-4">Type</th>
                                    <th class="py-3.5 px-4">Caller</th>
                                    <th class="py-3.5 px-4">Advisor</th>
                                    <th class="py-3.5 px-4">Status</th>
                                    <th class="py-3.5 px-4">Duration</th>
                                    <th class="py-3.5 px-4">Cost</th>
                                    <th class="py-3.5 px-6 text-right">Timestamp</th>
                                </tr>
                            </thead>
                            <tbody id="historyTableBody" class="divide-y divide-slate-100">
                                <!-- Dynamic JS -->
                            </tbody>
                        </table>
                    </div>
                </section>
            </div>

            <!-- ========================================================== -->
            <!-- TAB 6: SYSTEM HEALTH & DIAGNOSTICS -->
            <!-- ========================================================== -->
            <div id="tab-system" class="tab-content hidden space-y-6">
                <section class="bg-white border border-slate-200 rounded-2xl p-6 shadow-sm">
                    <h3 class="font-bold text-slate-900 text-base mb-4 flex items-center gap-2 pb-3 border-b border-slate-100">
                        <i class="fa-solid fa-server text-emerald-600"></i> Hostinger Infrastructure Status
                    </h3>
                    <div class="grid grid-cols-1 md:grid-cols-2 gap-4">
                        <div class="p-4 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between">
                            <div>
                                <p class="text-xs text-slate-500">Database Engine</p>
                                <p class="text-sm font-bold text-slate-900 mt-0.5">MariaDB (srv2109.hstgr.io)</p>
                            </div>
                            <span class="px-2.5 py-1 rounded-full text-xs font-bold bg-emerald-100 text-emerald-700">Healthy</span>
                        </div>
                        <div class="p-4 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between">
                            <div>
                                <p class="text-xs text-slate-500">PHP Environment</p>
                                <p class="text-sm font-bold text-slate-900 mt-0.5"><?= phpversion() ?> (OPcache Active)</p>
                            </div>
                            <span class="px-2.5 py-1 rounded-full text-xs font-bold bg-emerald-100 text-emerald-700">Active</span>
                        </div>
                        <div class="p-4 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between">
                            <div>
                                <p class="text-xs text-slate-500">WebRTC Signaling Engine</p>
                                <p class="text-sm font-bold text-slate-900 mt-0.5">Hybrid PHP Signaling + Firebase</p>
                            </div>
                            <span class="px-2.5 py-1 rounded-full text-xs font-bold bg-indigo-100 text-indigo-700">Online</span>
                        </div>
                        <div class="p-4 rounded-xl bg-slate-50 border border-slate-200 flex items-center justify-between">
                            <div>
                                <p class="text-xs text-slate-500">Uploads & Storage Directory</p>
                                <p class="text-sm font-bold text-slate-900 mt-0.5">/backend/uploads/ (Writable)</p>
                            </div>
                            <span class="px-2.5 py-1 rounded-full text-xs font-bold bg-emerald-100 text-emerald-700">775 OK</span>
                        </div>
                    </div>
                </section>
            </div>
        </main>
    </div>

    <!-- ============================================================== -->
    <!-- 3. TRANSCRIPT INSPECTION MODAL (LIGHT MODE) -->
    <!-- ============================================================== -->
    <div id="transcriptModal" class="fixed inset-0 bg-slate-900/50 backdrop-blur-sm z-50 hidden flex items-center justify-center p-4">
        <div class="bg-white border border-slate-200 rounded-2xl w-full max-w-2xl max-h-[90vh] flex flex-col shadow-2xl overflow-hidden">
            <!-- Modal Header -->
            <div class="p-5 border-b border-slate-100 flex items-center justify-between bg-slate-50/70">
                <div class="flex items-center gap-3">
                    <div id="modalTypeIcon" class="w-10 h-10 rounded-xl bg-purple-100 text-purple-700 flex items-center justify-center font-bold text-lg">
                        <i class="fa-solid fa-microphone-lines"></i>
                    </div>
                    <div>
                        <h4 id="modalRoomTitle" class="font-black text-slate-900 text-base">Consultation Audit Transcript</h4>
                        <p id="modalRoomId" class="text-xs text-slate-500 font-mono">Room ID: ...</p>
                    </div>
                </div>
                <button onclick="closeTranscriptModal()" class="w-8 h-8 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-600 flex items-center justify-center transition-colors">
                    <i class="fa-solid fa-xmark"></i>
                </button>
            </div>

            <!-- Call Summary Bar -->
            <div id="modalCallHeader" class="px-6 py-3 bg-indigo-50/50 border-b border-slate-100 text-xs text-slate-700 flex flex-wrap items-center justify-between gap-2">
                <!-- Injected by JS -->
            </div>

            <!-- Audio Waveform Banner for Audio Calls -->
            <div id="modalAudioBanner" class="hidden px-6 py-2.5 bg-amber-50 border-b border-amber-200 text-amber-800 text-xs font-semibold flex items-center gap-3">
                <i class="fa-solid fa-waveform-lines text-amber-600 text-base"></i>
                <span>HD Audio Voice Call Session • Audio Transcript Logged for Compliance</span>
            </div>

            <!-- Message Stream Body -->
            <div id="modalMessagesBody" class="p-6 overflow-y-auto space-y-3.5 flex-1 custom-scroll bg-slate-50/40">
                <!-- Injected by JS -->
            </div>

            <!-- Modal Footer -->
            <div class="p-4 border-t border-slate-200 bg-white flex items-center justify-between">
                <span id="modalMessageCount" class="text-xs text-slate-500 font-bold">0 Messages Logged</span>
                <div class="flex items-center gap-2">
                    <button onclick="printTranscript()" class="px-3.5 py-1.5 rounded-lg bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center gap-1.5 border border-slate-200 transition-colors">
                        <i class="fa-solid fa-print"></i>
                        <span>Print Audit</span>
                    </button>
                    <button onclick="closeTranscriptModal()" class="px-4 py-1.5 rounded-lg bg-indigo-600 hover:bg-indigo-700 text-white text-xs font-bold transition-colors">
                        Done
                    </button>
                </div>
            </div>
        </div>
    </div>

    <!-- ============================================================== -->
    <!-- 4. CLIENT JAVASCRIPT CONTROLLER (LIGHT MODE) -->
    <!-- ============================================================== -->
    <script>
        let liveData = { users: [], active_calls: [], recent_calls: [] };
        let activeTab = 'dashboard';
        let userFilterRole = 'all';
        let transcriptTypeFilter = '';

        // Clock
        function updateClock() {
            const now = new Date();
            document.getElementById('headerClock').textContent = now.toLocaleTimeString();
        }
        setInterval(updateClock, 1000);
        updateClock();

        // Switch Tabs
        function switchTab(tabId) {
            activeTab = tabId;
            document.querySelectorAll('.tab-content').forEach(el => el.classList.add('hidden'));
            const target = document.getElementById(`tab-${tabId}`);
            if (target) target.classList.remove('hidden');

            document.querySelectorAll('.nav-btn').forEach(b => {
                b.className = "nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-semibold transition-all text-slate-600 hover:text-slate-900 hover:bg-slate-100";
            });

            const activeBtn = document.getElementById(`nav-${tabId}`);
            if (activeBtn) {
                activeBtn.className = "nav-btn w-full flex items-center gap-3.5 px-4 py-3 rounded-xl text-xs font-bold transition-all text-indigo-700 bg-indigo-50 border border-indigo-200/70 shadow-sm";
            }

            const titles = {
                dashboard: 'Dashboard Overview',
                users: 'User Presence & Online Controls',
                calls: 'Live Active Consultations Monitor',
                transcripts: 'Security & Call Transcripts Archive',
                history: 'Historical Call Ledger & Billing',
                system: 'Hostinger System Health Diagnostics'
            };
            document.getElementById('currentTabTitle').textContent = titles[tabId] || 'Clarity Console';

            if (tabId === 'transcripts') {
                loadTranscripts();
            }
        }

        // Set Transcript Type Filter
        function setTranscriptTypeFilter(type) {
            transcriptTypeFilter = type;
            document.getElementById('typeFilterAll').className = type === '' ? 'px-3 py-1 rounded-lg bg-white shadow-sm text-slate-900' : 'px-3 py-1 rounded-lg text-slate-600 hover:text-slate-900';
            document.getElementById('typeFilterAudio').className = type === 'audio' ? 'px-3 py-1 rounded-lg bg-white shadow-sm text-slate-900' : 'px-3 py-1 rounded-lg text-slate-600 hover:text-slate-900';
            document.getElementById('typeFilterVideo').className = type === 'video' ? 'px-3 py-1 rounded-lg bg-white shadow-sm text-slate-900' : 'px-3 py-1 rounded-lg text-slate-600 hover:text-slate-900';
            loadTranscripts(document.getElementById('transcriptSearch').value);
        }

        // Fetch Live Stats from api.php
        async function refreshData(manual = false) {
            const icon = document.getElementById('refreshIcon');
            if (manual && icon) icon.classList.add('fa-spin');

            try {
                const res = await fetch('api.php?action=live_stats');
                const data = await res.json();
                if (!data.success) return;

                liveData = data;

                // Update Stat Badges
                const s = data.summary;
                document.getElementById('statClients').textContent = s.total_clients || 0;
                document.getElementById('statConsultants').textContent = s.total_consultants || 0;
                document.getElementById('statOnline').textContent = s.online_users || 0;
                document.getElementById('statActiveCalls').textContent = s.active_calls_count || 0;
                document.getElementById('statMessages').textContent = s.total_messages || 0;

                // Sidebar Badges
                document.getElementById('navOnlineBadge').textContent = `${s.online_users} Online`;
                document.getElementById('navLiveCallsBadge').textContent = s.active_calls_count;
                document.getElementById('navMessagesBadge').textContent = `${s.total_messages} msgs`;

                // Render Tables
                renderLiveCalls(data.active_calls || []);
                applyUserFilters();
                renderHistory(data.recent_calls || []);

                // If on transcripts tab, refresh transcripts too
                if (activeTab === 'transcripts' || activeTab === 'dashboard') {
                    loadTranscripts(document.getElementById('transcriptSearch')?.value || '');
                }

            } catch (err) {
                console.error("Failed to fetch live stats:", err);
            } finally {
                if (manual && icon) setTimeout(() => icon.classList.remove('fa-spin'), 600);
            }
        }

        // Render In-Flight Calls
        function renderLiveCalls(calls) {
            const tbody = document.getElementById('liveCallsTableBody');
            const dashContainer = document.getElementById('dashboardLiveCallsContainer');

            if (calls.length === 0) {
                const emptyHtml = `<div class="text-center py-6 text-slate-400 text-xs font-medium">No live consultations in-flight right now. System standby.</div>`;
                if (tbody) tbody.innerHTML = `<tr><td colspan="7" class="py-8 text-center text-slate-400 font-medium">No active calls in-flight.</td></tr>`;
                if (dashContainer) dashContainer.innerHTML = emptyHtml;
                return;
            }

            // Tab 3 Table
            let tableHtml = '';
            calls.forEach(c => {
                const isAudio = (c.call_type === 'audio');
                const typeBadge = isAudio
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-amber-50 text-amber-700 border border-amber-200">🎙️ HD Voice</span>`
                    : `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-indigo-50 text-indigo-700 border border-indigo-200">📹 HD Video</span>`;

                tableHtml += `
                    <tr class="hover:bg-slate-50 transition-colors">
                        <td class="py-3 px-6 font-mono text-slate-700 font-bold">${c.room_id}</td>
                        <td class="py-3 px-4">${typeBadge}</td>
                        <td class="py-3 px-4 font-bold text-slate-900">${c.caller_name || 'Client #' + c.caller_id}</td>
                        <td class="py-3 px-4 text-slate-700 font-medium">${c.receiver_name || 'Advisor #' + c.receiver_id}</td>
                        <td class="py-3 px-4">
                            <span class="px-2 py-0.5 rounded text-[10px] font-bold uppercase ${c.status === 'accepted' ? 'bg-emerald-100 text-emerald-800' : 'bg-amber-100 text-amber-800 animate-pulse'}">
                                ${c.status}
                            </span>
                        </td>
                        <td class="py-3 px-4 font-mono font-bold text-indigo-600">${formatSeconds(c.duration_seconds || 0)}</td>
                        <td class="py-3 px-6 text-right">
                            <button onclick="terminateCall('${c.room_id}')" class="px-3 py-1 bg-red-50 hover:bg-red-100 text-red-600 border border-red-200 rounded-lg text-xs font-bold transition-colors">
                                <i class="fa-solid fa-phone-slash mr-1"></i> Terminate
                            </button>
                        </td>
                    </tr>`;
            });
            if (tbody) tbody.innerHTML = tableHtml;

            // Dashboard Quick Widget
            if (dashContainer) {
                let dashHtml = '<div class="space-y-3">';
                calls.forEach(c => {
                    const isAudio = (c.call_type === 'audio');
                    dashHtml += `
                        <div class="bg-slate-50 p-4 rounded-xl border border-slate-200 flex items-center justify-between">
                            <div class="flex items-center gap-3">
                                <div class="w-9 h-9 rounded-xl ${isAudio ? 'bg-amber-100 text-amber-700' : 'bg-indigo-100 text-indigo-700'} flex items-center justify-center font-bold">
                                    <i class="fa-solid ${isAudio ? 'fa-microphone-lines' : 'fa-video'}"></i>
                                </div>
                                <div>
                                    <p class="text-xs font-bold text-slate-900">${c.caller_name || 'Client'} ↔ ${c.receiver_name || 'Advisor'}</p>
                                    <p class="text-[10px] text-slate-500 font-mono">${c.room_id} • ${formatSeconds(c.duration_seconds || 0)} elapsed</p>
                                </div>
                            </div>
                            <button onclick="terminateCall('${c.room_id}')" class="px-2.5 py-1 bg-red-50 hover:bg-red-100 text-red-600 border border-red-200 rounded-lg text-xs font-bold">
                                Terminate
                            </button>
                        </div>`;
                });
                dashHtml += '</div>';
                dashContainer.innerHTML = dashHtml;
            }
        }

        // Apply Filters for Users Table
        function filterUsers(role) {
            userFilterRole = role;
            ['all', 'client', 'consultant', 'online'].forEach(r => {
                const btn = document.getElementById(`btnFilter${r.charAt(0).toUpperCase() + r.slice(1)}`);
                if (btn) {
                    btn.className = (r === role)
                        ? "px-3 py-1.5 rounded-lg text-xs font-bold bg-indigo-600 text-white"
                        : "px-3 py-1.5 rounded-lg text-xs font-bold bg-slate-100 hover:bg-slate-200 text-slate-700";
                }
            });
            applyUserFilters();
        }

        function applyUserFilters() {
            const query = (document.getElementById('userSearch')?.value || '').toLowerCase().trim();
            const users = liveData.users || [];

            const filtered = users.filter(u => {
                if (userFilterRole === 'client' && u.role !== 'client') return false;
                if (userFilterRole === 'consultant' && u.role !== 'consultant') return false;
                if (userFilterRole === 'online' && parseInt(u.is_online) !== 1) return false;

                if (query) {
                    const matchName = (u.name || '').toLowerCase().includes(query);
                    const matchEmail = (u.email || '').toLowerCase().includes(query);
                    const matchRole = (u.role || '').toLowerCase().includes(query);
                    const matchTitle = (u.title || '').toLowerCase().includes(query);
                    return matchName || matchEmail || matchRole || matchTitle;
                }
                return true;
            });

            renderUsers(filtered);
        }

        // Render Users Table
        function renderUsers(users) {
            const tbody = document.getElementById('usersTableBody');
            if (!tbody) return;

            if (users.length === 0) {
                tbody.innerHTML = `<tr><td colspan="6" class="py-8 text-center text-slate-400">No users match query.</td></tr>`;
                return;
            }

            let html = '';
            users.forEach(u => {
                const isOnline = parseInt(u.is_online) === 1;
                const isConsultant = u.role === 'consultant';

                html += `
                    <tr class="hover:bg-slate-50 transition-colors">
                        <td class="py-3 px-6">
                            <div class="flex items-center gap-3">
                                <img src="${u.avatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?auto=format&fit=crop&w=100&q=80'}"
                                     class="w-8 h-8 rounded-full object-cover border border-slate-200">
                                <div>
                                    <p class="font-bold text-slate-900">${u.name}</p>
                                    <p class="text-[11px] text-slate-500">${u.email}</p>
                                </div>
                            </div>
                        </td>
                        <td class="py-3 px-4">
                            <span class="px-2 py-0.5 rounded text-[10px] font-bold uppercase ${isConsultant ? 'bg-teal-50 text-teal-700 border border-teal-200' : 'bg-blue-50 text-blue-700 border border-blue-200'}">
                                ${u.role}
                            </span>
                        </td>
                        <td class="py-3 px-4 text-slate-600 font-medium max-w-[200px] truncate">
                            ${u.title || u.category || 'Standard User'}
                        </td>
                        <td class="py-3 px-4 font-mono font-bold text-slate-800">
                            ${isConsultant ? '₹' + parseFloat(u.hourly_rate || 0).toFixed(0) : '—'}
                        </td>
                        <td class="py-3 px-4">
                            <button onclick="toggleOnline(${u.id}, ${isOnline ? 0 : 1})"
                                    class="flex items-center gap-2 px-2.5 py-1 rounded-full text-[11px] font-bold border transition-all ${isOnline ? 'bg-emerald-50 text-emerald-700 border-emerald-200 hover:bg-emerald-100' : 'bg-slate-100 text-slate-500 border-slate-200 hover:bg-slate-200'}">
                                <span class="w-2 h-2 rounded-full ${isOnline ? 'bg-emerald-500' : 'bg-slate-400'}"></span>
                                <span>${isOnline ? 'Online' : 'Offline'}</span>
                            </button>
                        </td>
                        <td class="py-3 px-6 text-right">
                            <button onclick="deleteUser(${u.id}, '${u.name}')" class="p-1.5 text-slate-400 hover:text-red-600 hover:bg-red-50 rounded-lg transition-colors" title="Delete Account">
                                <i class="fa-solid fa-trash-can text-xs"></i>
                            </button>
                        </td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        // Render Call History Ledger
        function renderHistory(calls) {
            const tbody = document.getElementById('historyTableBody');
            if (!tbody) return;

            if (calls.length === 0) {
                tbody.innerHTML = `<tr><td colspan="8" class="py-8 text-center text-slate-400">No past calls logged.</td></tr>`;
                return;
            }

            let html = '';
            calls.forEach(c => {
                const isAudio = (c.call_type === 'audio');
                const typeBadge = isAudio
                    ? `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-amber-50 text-amber-700 border border-amber-200">🎙️ Audio</span>`
                    : `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-indigo-50 text-indigo-700 border border-indigo-200">📹 Video</span>`;

                html += `
                    <tr class="hover:bg-slate-50 transition-colors">
                        <td class="py-3 px-6 font-mono text-slate-700 font-bold">${c.room_id}</td>
                        <td class="py-3 px-4">${typeBadge}</td>
                        <td class="py-3 px-4 font-bold text-slate-900">${c.caller_name || 'Client #' + c.caller_id}</td>
                        <td class="py-3 px-4 text-slate-700 font-medium">${c.receiver_name || 'Advisor #' + c.receiver_id}</td>
                        <td class="py-3 px-4">
                            <span class="px-2 py-0.5 rounded text-[10px] font-bold uppercase bg-slate-100 text-slate-700">
                                ${c.status}
                            </span>
                        </td>
                        <td class="py-3 px-4 font-mono font-bold text-slate-800">${formatSeconds(c.duration_seconds || 0)}</td>
                        <td class="py-3 px-4 font-mono font-bold text-emerald-600">₹${parseFloat(c.total_cost || 0).toFixed(2)}</td>
                        <td class="py-3 px-6 text-right font-mono text-slate-500 text-[11px]">${c.created_at}</td>
                    </tr>`;
            });
            tbody.innerHTML = html;
        }

        // Load & Filter Security Transcripts
        async function loadTranscripts(searchQuery = '') {
            try {
                let url = 'api.php?action=transcripts';
                if (searchQuery) url += '&search=' + encodeURIComponent(searchQuery);
                if (transcriptTypeFilter) url += '&type=' + encodeURIComponent(transcriptTypeFilter);

                const res = await fetch(url);
                const data = await res.json();

                const tbody = document.getElementById('transcriptsTableBody');
                const quickContainer = document.getElementById('dashboardTranscriptsContainer');

                if (!data.success || !data.transcripts || data.transcripts.length === 0) {
                    const emptyHtml = `<div class="text-center py-6 text-slate-400 text-xs">No transcripts matching criteria. In-call text messages are recorded here for security audit.</div>`;
                    if (tbody) tbody.innerHTML = `<tr><td colspan="8" class="py-8 text-center text-slate-400">No transcripts recorded.</td></tr>`;
                    if (quickContainer) quickContainer.innerHTML = emptyHtml;
                    return;
                }

                // Render Table in Transcripts Tab
                let tableHtml = '';
                data.transcripts.forEach(t => {
                    const isAudio = (t.call_type === 'audio');
                    const typeBadge = isAudio
                        ? `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-amber-50 text-amber-700 border border-amber-200">🎙️ Audio Call</span>`
                        : `<span class="px-2 py-0.5 rounded text-[10px] font-bold bg-indigo-50 text-indigo-700 border border-indigo-200">📹 Video Call</span>`;

                    tableHtml += `
                        <tr class="hover:bg-slate-50 transition-colors">
                            <td class="py-3 px-6 font-mono text-slate-700 font-bold">${t.room_id}</td>
                            <td class="py-3 px-4">${typeBadge}</td>
                            <td class="py-3 px-4 font-bold text-slate-900">${t.caller_name || 'Client'}</td>
                            <td class="py-3 px-4 text-slate-700 font-medium">${t.receiver_name || 'Consultant'}</td>
                            <td class="py-3 px-4">
                                <span class="px-2 py-0.5 rounded text-[10px] font-bold bg-purple-100 text-purple-700 border border-purple-200">
                                    ${t.message_count} msgs
                                </span>
                            </td>
                            <td class="py-3 px-4 text-slate-600 max-w-[220px] truncate italic">"${t.snippet || '...'}"</td>
                            <td class="py-3 px-4 text-slate-500 text-[11px] font-mono">${t.last_message_at}</td>
                            <td class="py-3 px-6 text-right">
                                <button onclick="viewTranscriptDetail('${t.room_id}')" class="px-3 py-1 bg-purple-50 hover:bg-purple-100 text-purple-700 border border-purple-200 rounded-lg text-xs font-bold transition-colors">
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
                        const isAudio = (t.call_type === 'audio');
                        quickHtml += `
                            <div class="bg-slate-50 p-4 rounded-xl border border-slate-200 flex items-center justify-between">
                                <div class="flex items-center gap-3">
                                    <div class="w-8 h-8 rounded-lg ${isAudio ? 'bg-amber-100 text-amber-700' : 'bg-purple-100 text-purple-700'} flex items-center justify-center font-bold text-xs">
                                        <i class="fa-solid ${isAudio ? 'fa-microphone-lines' : 'fa-message'}"></i>
                                    </div>
                                    <div>
                                        <p class="text-xs font-bold text-slate-900">${t.caller_name || 'Client'} ↔ ${t.receiver_name || 'Advisor'} (${t.message_count} msgs)</p>
                                        <p class="text-[11px] text-slate-500 italic truncate max-w-md">"${t.snippet || ''}"</p>
                                    </div>
                                </div>
                                <button onclick="viewTranscriptDetail('${t.room_id}')" class="px-3 py-1 bg-purple-50 hover:bg-purple-100 text-purple-700 border border-purple-200 rounded-lg text-xs font-bold">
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

        // View Detailed Transcript in Light Mode Modal
        async function viewTranscriptDetail(roomId) {
            try {
                const res = await fetch(`api.php?action=transcript_detail&room_id=${encodeURIComponent(roomId)}`);
                const data = await res.json();

                if (!data.success) {
                    alert(data.message || 'Error loading transcript');
                    return;
                }

                document.getElementById('modalRoomId').textContent = `Room ID: ${roomId}`;
                const call = data.call || {};
                const messages = data.messages || [];

                const isAudio = (call.call_type === 'audio');
                const modalTypeIcon = document.getElementById('modalTypeIcon');
                if (isAudio) {
                    modalTypeIcon.className = "w-10 h-10 rounded-xl bg-amber-100 text-amber-700 flex items-center justify-center font-bold text-lg";
                    modalTypeIcon.innerHTML = `<i class="fa-solid fa-microphone-lines"></i>`;
                    document.getElementById('modalAudioBanner').classList.remove('hidden');
                } else {
                    modalTypeIcon.className = "w-10 h-10 rounded-xl bg-indigo-100 text-indigo-700 flex items-center justify-center font-bold text-lg";
                    modalTypeIcon.innerHTML = `<i class="fa-solid fa-video"></i>`;
                    document.getElementById('modalAudioBanner').classList.add('hidden');
                }

                document.getElementById('modalCallHeader').innerHTML = `
                    <div class="flex items-center gap-2">
                        <span class="text-slate-500 font-semibold">Client:</span> <strong class="text-slate-900 font-bold">${call.caller_name || 'Client'}</strong>
                        <span class="mx-2 text-slate-400">↔</span>
                        <span class="text-slate-500 font-semibold">Advisor:</span> <strong class="text-slate-900 font-bold">${call.receiver_name || 'Advisor'}</strong>
                        <span class="ml-3 px-2 py-0.5 rounded text-[10px] uppercase font-bold ${isAudio ? 'bg-amber-100 text-amber-800' : 'bg-indigo-100 text-indigo-800'}">${isAudio ? '🎙️ Audio' : '📹 Video'}</span>
                    </div>
                    <div class="font-mono text-slate-600 font-bold">
                        Duration: ${formatSeconds(call.duration_seconds || 0)} • Cost: ₹${parseFloat(call.total_cost || 0).toFixed(2)}
                    </div>
                `;

                const msgBody = document.getElementById('modalMessagesBody');
                if (messages.length === 0) {
                    msgBody.innerHTML = `<div class="text-center py-8 text-slate-400 text-xs">No text messages recorded during this consultation session.</div>`;
                } else {
                    let msgHtml = '';
                    messages.forEach(m => {
                        const isConsultant = (m.sender_role === 'consultant');
                        msgHtml += `
                            <div class="flex flex-col ${isConsultant ? 'items-end' : 'items-start'}">
                                <div class="flex items-center gap-2 mb-1">
                                    <span class="text-[11px] font-bold ${isConsultant ? 'text-teal-700' : 'text-blue-700'}">${m.sender_name || 'User'}</span>
                                    <span class="text-[9px] uppercase font-black px-1.5 py-0.5 rounded ${isConsultant ? 'bg-teal-100 text-teal-800' : 'bg-blue-100 text-blue-800'}">${isConsultant ? 'Advisor Pro' : 'Client'}</span>
                                    <span class="text-[10px] text-slate-400 font-mono">${m.created_at}</span>
                                </div>
                                <div class="p-3.5 rounded-2xl max-w-lg text-xs leading-relaxed shadow-sm ${isConsultant ? 'bg-indigo-600 text-white rounded-tr-none' : 'bg-white border border-slate-200 text-slate-900 rounded-tl-none'}">
                                    ${escapeHtml(m.message)}
                                </div>
                            </div>`;
                    });
                    msgBody.innerHTML = msgHtml;
                }

                document.getElementById('modalMessageCount').textContent = `${messages.length} Messages Logged in Session`;
                document.getElementById('transcriptModal').classList.remove('hidden');

            } catch (e) {
                console.error("Transcript detail error:", e);
            }
        }

        function closeTranscriptModal() {
            document.getElementById('transcriptModal').classList.add('hidden');
        }

        function printTranscript() {
            window.print();
        }

        // Actions: Toggle Online Presence
        async function toggleOnline(userId, newStatus) {
            try {
                const fd = new FormData();
                fd.append('user_id', userId);
                fd.append('is_online', newStatus);

                const res = await fetch('api.php?action=toggle_online', { method: 'POST', body: fd });
                const data = await res.json();
                if (data.success) {
                    refreshData();
                } else {
                    alert(data.message || 'Operation failed');
                }
            } catch (e) {
                console.error(e);
            }
        }

        // Actions: Terminate Call
        async function terminateCall(roomId) {
            if (!confirm(`Are you sure you want to terminate active consultation ${roomId}?`)) return;

            try {
                const fd = new FormData();
                fd.append('room_id', roomId);

                const res = await fetch('api.php?action=terminate_call', { method: 'POST', body: fd });
                const data = await res.json();
                if (data.success) {
                    refreshData(true);
                } else {
                    alert(data.message || 'Failed to terminate call');
                }
            } catch (e) {
                console.error(e);
            }
        }

        // Actions: Delete User
        async function deleteUser(userId, name) {
            if (!confirm(`Permanently remove ${name} (ID: ${userId}) from Clarity platform?`)) return;

            try {
                const fd = new FormData();
                fd.append('user_id', userId);

                const res = await fetch('api.php?action=delete_user', { method: 'POST', body: fd });
                const data = await res.json();
                if (data.success) {
                    refreshData();
                } else {
                    alert(data.message || 'Failed to delete user');
                }
            } catch (e) {
                console.error(e);
            }
        }

        // Helpers
        function formatSeconds(secs) {
            const m = Math.floor(secs / 60).toString().padLeft(2, '0');
            const s = (secs % 60).toString().padLeft(2, '0');
            return `${m}:${s}`;
        }

        function escapeHtml(str) {
            if (!str) return '';
            return str.replace(/[&<>"']/g, function(m) {
                return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;' }[m];
            });
        }

        // Initial Data Fetch & 3-second Heartbeat
        refreshData();
        setInterval(refreshData, 3000);
    </script>
</body>
</html>
