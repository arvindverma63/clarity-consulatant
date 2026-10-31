<?php

namespace Clarity\Docs;

use OpenApi\Attributes as OA;

#[OA\Info(
    version: "1.0.0",
    title: "Clarity Video Consultation API",
    description: "Production RESTful API for Clarity - On-demand video consultation and consultant booking platform with WebRTC real-time signaling.",
    contact: new OA\Contact(
        name: "Arvind Verma",
        url: "https://github.com/arvindverma63/clarity-consulatant"
    )
)]
#[OA\Server(
    url: "../",
    description: "Relative Server URL"
)]
#[OA\Server(
    url: "https://srv2109.hstgr.io/api",
    description: "Hostinger Production Server"
)]
#[OA\Server(
    url: "http://localhost/clarity/backend",
    description: "Local Development Server"
)]
#[OA\SecurityScheme(
    securityScheme: "BearerAuth",
    type: "http",
    name: "BearerAuth",
    scheme: "bearer",
    bearerFormat: "JWT",
    description: "Enter Bearer token received from /api/auth/login.php or /api/auth/register.php"
)]
class OpenApiSpec
{
}
