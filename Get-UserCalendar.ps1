#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.Calendar
<#
.SYNOPSIS
    Läser ut kalenderhändelser för vald användare via Microsoft Graph.
.EXAMPLE
    .\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se -Days 14
#>
[CmdletBinding()]
param(
    # UPN eller objekt-id för användaren vars kalender ska läsas
    [Parameter(Mandatory)][string]$UserId,
    [datetime]$Start = (Get-Date).Date,
    # Slutdatum (exklusivt). Om det anges ignoreras -Days.
    [datetime]$End,
    [int]$Days = 7,
    # Namn på en specifik kalender i brevlådan, t.ex. "Skolsociala team, TEST". Utelämnas = standardkalendern.
    [string]$CalendarName,
    # Om angivet: app-only-inloggning med certifikat (kräver Calendars.Read som application-behörighet + admin consent)
    [string]$CertificateThumbprint,
    # Alternativ app-only-inloggning med klienthemlighet (SecureString)
    [securestring]$ClientSecret
)

$ClientId = '77e19636-5006-45ee-b8df-16d06746360c'
$TenantId = 'b0b2c7c9-3976-4e33-a0ba-1af04c8baeff'

if ($ClientSecret) {
    # ClientId ligger i credential-objektet, så -ClientId anges inte här
    $cred = [pscredential]::new($ClientId, $ClientSecret)
    Connect-MgGraph -TenantId $TenantId -ClientSecretCredential $cred -NoWelcome
} elseif ($CertificateThumbprint) {
    # App-only: behörigheterna kommer från appregistreringen (inga -Scopes)
    Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -CertificateThumbprint $CertificateThumbprint -NoWelcome
} else {
    Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -Scopes 'Calendars.Read.Shared' -NoWelcome
}

if ($PSBoundParameters.ContainsKey('End')) {
    $end = $End
} else {
    $end = $Start.AddDays($Days)
}
if ($end -le $Start) { throw "-End ($end) måste vara senare än -Start ($Start)." }

$calParams = @{}
if ($CalendarName) {
    $cals = @(Get-MgUserCalendar -UserId $UserId -All | Where-Object Name -eq $CalendarName)
    if ($cals.Count -eq 0) {
        $names = (Get-MgUserCalendar -UserId $UserId -All).Name -join ', '
        throw "Hittar ingen kalender '$CalendarName' hos $UserId. Tillgängliga: $names"
    }
    if ($cals.Count -gt 1) { throw "Flera kalendrar heter '$CalendarName' hos $UserId." }
    $calParams.CalendarId = $cals[0].Id
}

# CalendarView expanderar återkommande serier till enskilda förekomster
$events = Get-MgUserCalendarView -UserId $UserId @calParams `
    -StartDateTime $Start.ToString('o') `
    -EndDateTime $end.ToString('o') `
    -Property subject, categories, start, end, isCancelled, isAllDay `
    -PageSize 100 -All `
    -Header @{ Prefer = 'outlook.timezone="W. Europe Standard Time"' }

$events | ForEach-Object {
    $s = [datetime]$_.Start.DateTime
    $e = [datetime]$_.End.DateTime
    [pscustomobject]@{
        Subject    = $_.Subject
        Categories = $_.Categories -join ', '
        Start      = $s
        End        = $e
        Hours      = if ($_.IsAllDay) { 0 } else { [math]::Round(($e - $s).TotalHours, 2) }
        IsCancelled = $_.IsCancelled
    }
} | Sort-Object Start
