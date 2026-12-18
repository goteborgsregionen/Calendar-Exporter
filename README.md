# Calendar-Exporter

PowerShell-skript som läser ut kalenderhändelser för en vald användare via Microsoft Graph.

`Get-UserCalendar.ps1` hämtar alla händelser i ett datumintervall och returnerar dem som objekt, sorterade på starttid. Återkommande möten expanderas till enskilda förekomster, och tiderna anges i svensk tid (W. Europe Standard Time).

## Förutsättningar

- PowerShell 7 eller Windows PowerShell 5.1
- Modulerna `Microsoft.Graph.Authentication` och `Microsoft.Graph.Calendar`:

  ```powershell
  Install-Module Microsoft.Graph.Authentication, Microsoft.Graph.Calendar -Scope CurrentUser
  ```

- Behörighet att läsa den kalender du frågar efter (se [Inloggning](#inloggning))

## Ladda ner

**Med git:**

```powershell
git clone https://github.com/goteborgsregionen/Calendar-Exporter.git
cd Calendar-Exporter
```

**Utan git:** öppna <https://github.com/goteborgsregionen/Calendar-Exporter>, välj **Code** → **Download ZIP** och packa upp filen.

Om skriptet laddats ner som ZIP kan Windows blockera det. Ta i så fall bort blockeringen:

```powershell
Unblock-File .\Get-UserCalendar.ps1
```

## Användning

```powershell
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se -Days 14
```

### Parametrar

| Parameter | Obligatorisk | Beskrivning |
|---|---|---|
| `-UserId` | Ja | UPN (e-postadress) eller objekt-id för användaren vars kalender ska läsas. |
| `-Start` | Nej | Startdatum. Standard är dagens datum. |
| `-End` | Nej | Slutdatum (exklusivt). Om det anges ignoreras `-Days`. |
| `-Days` | Nej | Antal dagar från `-Start`. Standard är 7. |
| `-CalendarName` | Nej | Namn på en specifik kalender i brevlådan. Utelämnas den används standardkalendern. |
| `-CertificateThumbprint` | Nej | Tumavtryck för certifikat vid app-only-inloggning. |
| `-ClientSecret` | Nej | Klienthemlighet (`SecureString`) vid app-only-inloggning. |

### Resultat

Varje händelse returneras med följande fält:

| Fält | Beskrivning |
|---|---|
| `Subject` | Händelsens rubrik |
| `Categories` | Kategorier, kommaseparerade |
| `Start` | Starttid |
| `End` | Sluttid |
| `Hours` | Längd i timmar, avrundat till två decimaler. Heldagshändelser ger 0. |
| `IsCancelled` | Om händelsen är inställd |

### Exempel

Läs en namngiven kalender under en viss period:

```powershell
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se `
    -CalendarName 'Skolsociala team, TEST' -Start 2026-01-01 -End 2026-02-01
```

Exportera till CSV som går att öppna i Excel:

```powershell
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se -Days 30 |
    Export-Csv .\kalender.csv -NoTypeInformation -Encoding utf8BOM -Delimiter ';'
```

`utf8BOM` kräver PowerShell 7. I Windows PowerShell 5.1 används `-Encoding UTF8`.

Summera timmar per kategori:

```powershell
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se -Days 30 |
    Where-Object { -not $_.IsCancelled } |
    Group-Object Categories |
    Select-Object Name, @{ n = 'Hours'; e = { ($_.Group | Measure-Object Hours -Sum).Sum } }
```

## Inloggning

Skriptet stöder tre sätt att logga in mot Microsoft Graph:

| Sätt | Anges med | Behörighet |
|---|---|---|
| Interaktiv inloggning (standard) | Inga extra parametrar | Delegerad `Calendars.Read.Shared`. Du kan läsa din egen kalender och kalendrar som delats med dig. |
| App-only med certifikat | `-CertificateThumbprint` | Applikationsbehörigheten `Calendars.Read` med admin consent. |
| App-only med klienthemlighet | `-ClientSecret` | Applikationsbehörigheten `Calendars.Read` med admin consent. |

Exempel med certifikat:

```powershell
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se `
    -CertificateThumbprint '<tumavtryck>'
```

Exempel med klienthemlighet, där hemligheten matas in utan att visas på skärmen:

```powershell
$secret = Read-Host 'Klienthemlighet' -AsSecureString
.\Get-UserCalendar.ps1 -UserId anna.andersson@goteborgsregionen.se -ClientSecret $secret
```

Klient-id och tenant-id för appregistreringen är inlagda i skriptet (`$ClientId` och `$TenantId`). Ändra dem om skriptet ska användas mot en annan appregistrering eller tenant.
