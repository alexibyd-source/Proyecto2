param(
    [Parameter(Mandatory)] [string] $SupabaseUrl,
    [Parameter(Mandatory)] [string] $PublishableKey,
    [Parameter(Mandatory)] [object[]] $Accounts
)

$ErrorActionPreference = 'Stop'
$baseUrl = $SupabaseUrl.TrimEnd('/')

function New-TripPdf([string] $Title, [string] $City, [string] $Note) {
    # Text and PDF objects are ASCII, so character indexes are also byte offsets.
    $stream = "BT /F1 23 Tf 55 755 Td ($Title) Tj 0 -45 Td /F1 14 Tf ($City) Tj 0 -30 Td ($Note) Tj 0 -50 Td /F1 10 Tf (ViajeTogether - documento de prueba) Tj ET"
    $objects = @(
        '<< /Type /Catalog /Pages 2 0 R >>'
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>'
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>'
        '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>'
        "<< /Length $($stream.Length) >>`nstream`n$stream`nendstream"
    )
    $pdf = [Text.StringBuilder]::new("%PDF-1.4`n")
    $offsets = foreach ($i in 0..($objects.Count - 1)) {
        $pdf.Length
        [void] $pdf.Append("$($i + 1) 0 obj`n$($objects[$i])`nendobj`n")
    }
    $xrefOffset = $pdf.Length
    [void] $pdf.Append("xref`n0 6`n0000000000 65535 f `n")
    foreach ($offset in $offsets) {
        [void] $pdf.Append(("{0:D10} 00000 n `n" -f $offset))
    }
    [void] $pdf.Append("trailer`n<< /Size 6 /Root 1 0 R >>`nstartxref`n$xrefOffset`n%%EOF`n")
    return ,([Text.Encoding]::ASCII.GetBytes($pdf.ToString()))
}

$documents = @(
    @{ Group = 1; Author = 2;  File = 'billete.png'; Title = 'Billete de muestra de Lisboa' }
    @{ Group = 2; Author = 11; File = 'llegada.pdf'; Title = 'Punto de encuentro'; City = 'Sevilla'; Note = 'Nos reunimos en la entrada principal de la estacion a las 10:00.' }
    @{ Group = 3; Author = 23; File = 'alojamiento.pdf'; Title = 'Ficha de alojamiento'; City = 'Granada'; Note = 'Entrada desde las 15:00. Salida antes de las 11:00.' }
    @{ Group = 4; Author = 34; File = 'itinerario.pdf'; Title = 'Itinerario del grupo'; City = 'Oporto'; Note = 'Paseo por la ribera a las 11:00. Comida de grupo a las 14:00.' }
)

foreach ($document in $documents) {
    $email = 'viajero{0:D3}@example.test' -f $document.Author
    $account = @($Accounts | Where-Object { $_.Email -eq $email })
    if ($account.Count -ne 1 -or -not $account[0].Password) {
        throw "Falta la cuenta de prueba $email."
    }
    $signIn = @{ email = $email; password = $account[0].Password } | ConvertTo-Json -Compress
    $session = Invoke-RestMethod -Method Post -Uri "$baseUrl/auth/v1/token?grant_type=password" -Headers @{ apikey = $PublishableKey } -ContentType 'application/json' -Body $signIn -TimeoutSec 30
    $headers = @{ apikey = $PublishableKey; Authorization = "Bearer $($session.access_token)" }
    $trip = 'c1ed1000-2026-4d10-8000-{0:D12}' -f $document.Group
    $path = "$trip/$($session.user.id)/prueba-$($document.File)"
    $metadata = @{ p_trip = $trip; p_title = $document.Title; p_path = $path } | ConvertTo-Json -Compress
    $register = @{ Method = 'Post'; Uri = "$baseUrl/rest/v1/rpc/register_document"; Headers = $headers; ContentType = 'application/json'; Body = $metadata; TimeoutSec = 30 }
    if ($document.File -eq 'billete.png') {
        $bytes = [IO.File]::ReadAllBytes((Join-Path $PSScriptRoot '../supabase/seed/billete.png'))
        $mime = 'image/png'
    } else {
        $bytes = New-TripPdf $document.Title $document.City $document.Note
        $mime = 'application/pdf'
    }

    $encodedPath = [Uri]::EscapeDataString($path)
    $existing = Invoke-RestMethod -Uri "$baseUrl/rest/v1/trip_documents?select=id&storage_path=eq.$encodedPath" -Headers $headers -TimeoutSec 30
    if ($existing.Count -gt 0) {
        $id = $existing[0].id
    } else {
        $uploadError = $null
        try {
            $null = Invoke-RestMethod -Method Post -Uri "$baseUrl/storage/v1/object/trip-documents/$path" -Headers $headers -ContentType $mime -Body $bytes -TimeoutSec 30
        } catch {
            $uploadError = $_
        }
        # A concurrent upload or a lost response may have already stored the file.
        try { $id = Invoke-RestMethod @register } catch {
            if ($uploadError) { throw $uploadError }
            throw
        }
    }

    $download = [IO.Path]::GetTempFileName()
    try {
        $null = Invoke-WebRequest -UseBasicParsing -Uri "$baseUrl/storage/v1/object/authenticated/trip-documents/$path" -Headers $headers -OutFile $download -TimeoutSec 30
        $sha = [Security.Cryptography.SHA256]::Create()
        try { $expected = [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') } finally { $sha.Dispose() }
        if ((Get-FileHash -LiteralPath $download -Algorithm SHA256).Hash -ne $expected) {
            throw "El contenido descargado no coincide con $path."
        }
    } finally {
        Remove-Item -LiteralPath $download -ErrorAction SilentlyContinue
    }
    [pscustomobject] @{ TripId = $trip; Author = $email; DocumentId = $id; Title = $document.Title; StoragePath = $path }
}
