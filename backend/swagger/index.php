<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <title>Clarity API — Interactive Documentation & Swagger UI</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <link rel="icon" type="image/png" href="https://cdn-icons-png.flaticon.com/512/3059/3059518.png">

  <!-- Swagger UI CSS -->
  <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/5.11.0/swagger-ui.min.css">
  
  <style>
    :root {
      --primary: #0f766e;
      --primary-dark: #115e59;
      --primary-light: #14b8a6;
      --accent: #4f46e5;
      --bg: #f8fafc;
      --text: #0f172a;
    }

    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      background-color: var(--bg);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif;
      color: var(--text);
    }

    /* Top Brand Navigation Bar */
    .clarity-header {
      background: linear-gradient(135deg, #0f766e 0%, #115e59 100%);
      color: #ffffff;
      padding: 14px 28px;
      display: flex;
      align-items: center;
      justify-content: space-between;
      box-shadow: 0 4px 12px rgba(15, 118, 110, 0.2);
      position: sticky;
      top: 0;
      z-index: 1000;
    }

    .brand-section {
      display: flex;
      align-items: center;
      gap: 12px;
    }

    .brand-logo {
      width: 38px;
      height: 38px;
      background: rgba(255, 255, 255, 0.2);
      border-radius: 10px;
      display: flex;
      align-items: center;
      justify-content: center;
      backdrop-filter: blur(4px);
    }

    .brand-logo svg {
      width: 22px;
      height: 22px;
      fill: #ffffff;
    }

    .brand-text h1 {
      font-size: 19px;
      font-weight: 700;
      letter-spacing: 0.5px;
    }

    .brand-text p {
      font-size: 12px;
      opacity: 0.85;
    }

    /* View Switcher Tabs */
    .view-switcher {
      display: flex;
      align-items: center;
      background: rgba(0, 0, 0, 0.2);
      padding: 4px;
      border-radius: 10px;
      gap: 4px;
    }

    .switcher-btn {
      background: transparent;
      border: none;
      color: rgba(255, 255, 255, 0.85);
      font-size: 13px;
      font-weight: 600;
      padding: 6px 14px;
      border-radius: 8px;
      cursor: pointer;
      transition: all 0.2s ease;
      display: flex;
      align-items: center;
      gap: 6px;
    }

    .switcher-btn:hover {
      background: rgba(255, 255, 255, 0.15);
      color: #ffffff;
    }

    .switcher-btn.active {
      background: #ffffff;
      color: var(--primary-dark);
      box-shadow: 0 2px 6px rgba(0,0,0,0.15);
    }

    .header-actions {
      display: flex;
      align-items: center;
      gap: 10px;
    }

    .nav-btn {
      color: #ffffff;
      text-decoration: none;
      font-size: 13px;
      font-weight: 600;
      padding: 7px 14px;
      background: rgba(255, 255, 255, 0.15);
      border-radius: 8px;
      transition: background 0.2s ease;
      display: inline-flex;
      align-items: center;
      gap: 6px;
    }

    .nav-btn:hover {
      background: rgba(255, 255, 255, 0.25);
    }

    .nav-btn-primary {
      background: #ffffff;
      color: var(--primary-dark);
    }

    .nav-btn-primary:hover {
      background: #f1f5f9;
    }

    /* Content Containers */
    .view-panel {
      display: none;
      min-height: calc(100vh - 68px);
    }

    .view-panel.active {
      display: block;
    }

    /* Custom Polish for Swagger UI */
    .swagger-ui .topbar { display: none !important; }
    .swagger-ui .info { margin: 24px 0 !important; }
    .swagger-ui .info .title { color: var(--primary-dark); font-size: 32px; font-weight: 800; }
    .swagger-ui .scheme-container { background: #ffffff; box-shadow: 0 1px 4px rgba(0,0,0,0.05); padding: 14px 0; }
    .swagger-ui .btn.authorize { color: var(--primary); border-color: var(--primary); }
    .swagger-ui .btn.authorize svg { fill: var(--primary); }
    .swagger-ui .opblock.opblock-post { border-color: #10b981; background: rgba(16, 185, 129, 0.05); }
    .swagger-ui .opblock.opblock-post .opblock-summary-method { background: #10b981; }
    .swagger-ui .opblock.opblock-get { border-color: #3b82f6; background: rgba(59, 130, 246, 0.05); }
    .swagger-ui .opblock.opblock-get .opblock-summary-method { background: #3b82f6; }
  </style>
</head>
<body>

  <!-- Header Bar -->
  <header class="clarity-header">
    <div class="brand-section">
      <div class="brand-logo">
        <svg viewBox="0 0 24 24"><path d="M17 10.5V7c0-.55-.45-1-1-1H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4z"/></svg>
      </div>
      <div class="brand-text">
        <h1>Clarity Consultant API</h1>
        <p>Real-Time Video Calling & Consultant Platform • PHP & WebRTC</p>
      </div>
    </div>

    <!-- UI View Switcher -->
    <div class="view-switcher">
      <button class="switcher-btn active" onclick="switchView('swagger')">
        ⚡ Swagger UI
      </button>
      <button class="switcher-btn" onclick="switchView('scalar')">
        ✨ Modern Scalar UI
      </button>
      <button class="switcher-btn" onclick="switchView('redoc')">
        📑 ReDoc
      </button>
    </div>

    <div class="header-actions">
      <a href="./openapi.json" target="_blank" class="nav-btn">
        <span>📄 OpenAPI Spec</span>
      </a>
      <a href="../setup_db.php" target="_blank" class="nav-btn nav-btn-primary">
        <span>🛠️ Setup DB</span>
      </a>
    </div>
  </header>

  <!-- 1. Swagger UI View -->
  <div id="view-swagger" class="view-panel active">
    <div id="swagger-ui"></div>
  </div>

  <!-- 2. Modern Scalar UI View -->
  <div id="view-scalar" class="view-panel">
    <script id="api-reference" data-url="./openapi.json"></script>
    <script src="https://cdn.jsdelivr.net/npm/@scalar/api-reference"></script>
  </div>

  <!-- 3. ReDoc View -->
  <div id="view-redoc" class="view-panel">
    <div id="redoc-container"></div>
  </div>

  <!-- Swagger JS Dependencies -->
  <script src="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/5.11.0/swagger-ui-bundle.min.js"></script>
  <script src="https://cdnjs.cloudflare.com/ajax/libs/swagger-ui/5.11.0/swagger-ui-standalone-preset.min.js"></script>
  <!-- ReDoc JS Dependency -->
  <script src="https://cdn.redoc.ly/redoc/latest/bundles/redoc.standalone.js"></script>

  <script>
    // Initialize Swagger UI
    window.onload = function() {
      window.ui = SwaggerUIBundle({
        url: "./openapi.json",
        dom_id: '#swagger-ui',
        deepLinking: true,
        presets: [
          SwaggerUIBundle.presets.apis,
          SwaggerUIStandalonePreset
        ],
        plugins: [
          SwaggerUIBundle.plugins.DownloadUrl
        ],
        layout: "StandaloneLayout",
        defaultModelsExpandDepth: 1,
        defaultModelExpandDepth: 1,
        docExpansion: "list",
        persistAuthorization: true,
        filter: true
      });
    };

    // Tab switcher between Swagger, Scalar, and ReDoc
    let redocLoaded = false;
    function switchView(viewName) {
      document.querySelectorAll('.switcher-btn').forEach(b => b.classList.remove('active'));
      document.querySelectorAll('.view-panel').forEach(p => p.classList.remove('active'));

      if (viewName === 'swagger') {
        document.querySelectorAll('.switcher-btn')[0].classList.add('active');
        document.getElementById('view-swagger').classList.add('active');
      } else if (viewName === 'scalar') {
        document.querySelectorAll('.switcher-btn')[1].classList.add('active');
        document.getElementById('view-scalar').classList.add('active');
      } else if (viewName === 'redoc') {
        document.querySelectorAll('.switcher-btn')[2].classList.add('active');
        document.getElementById('view-redoc').classList.add('active');
        if (!redocLoaded && window.Redoc) {
          Redoc.init('./openapi.json', {}, document.getElementById('redoc-container'));
          redocLoaded = true;
        }
      }
    }
  </script>
</body>
</html>
