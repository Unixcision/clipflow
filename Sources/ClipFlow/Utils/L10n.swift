import Foundation

/// Two-language strings, picked from the Mac's own language setting.
///
/// The app is packaged by hand — `scripts/build-app.sh` copies the binary into a
/// bundle it assembles itself — so there is no `.lproj` tree for
/// `NSLocalizedString` to look into. Rather than complicate the packaging for
/// two languages, the strings live here and are chosen at runtime.
///
/// Spanish when the user's preferred language is Spanish (`es`, `es-ES`,
/// `es-419`, …), English everywhere else.
enum L10n {
    /// Resolved once — the preferred language cannot change while we run.
    static let isSpanish: Bool = {
        guard let preferred = Locale.preferredLanguages.first else { return false }
        return Locale(identifier: preferred).language.languageCode?.identifier == "es"
    }()

    /// `L10n.t("Paste", "Pegar")`
    static func t(_ english: String, _ spanish: String) -> String {
        isSpanish ? spanish : english
    }

    // MARK: Search

    static let searchPlaceholder = t("Search clipboard history…", "Buscar en el historial…")

    // MARK: Filters

    static let filterAll = t("All", "Todo")
    static let filterText = t("Text", "Texto")
    static let filterImages = t("Images", "Imágenes")
    static let filterLinks = t("Links", "Enlaces")
    static let filterFiles = t("Files", "Archivos")

    // MARK: Item kinds

    static let kindText = t("Text", "Texto")
    static let kindImage = t("Image", "Imagen")
    static let kindScreenshot = t("Screenshot", "Captura")
    static let kindFile = t("File", "Archivo")
    static let kindLink = t("Link", "Enlace")
    static let kindColor = t("Color", "Color")

    // MARK: Actions

    static let paste = t("Paste", "Pegar")
    static let pin = t("Pin", "Fijar")
    static let unpin = t("Unpin", "No fijar")
    static let delete = t("Delete", "Eliminar")
    static let navigate = t("Navigate", "Navegar")
    static let close = t("Close", "Cerrar")

    // MARK: Empty states

    static let emptyClipboardTitle = t("Clipboard is empty", "El portapapeles está vacío")
    static let emptyClipboardBody = t("Copy something and it will show up here.",
                                      "Copia algo y aparecerá aquí.")
    static let emptyKindTitle = t("Nothing here yet", "Aquí todavía no hay nada")
    static let emptyKindBody = t("No items of this type in your history.",
                                 "No hay elementos de este tipo en tu historial.")
    static let nothingSelected = t("Nothing selected", "Nada seleccionado")

    // MARK: Counters

    static func countOf(_ shown: Int, _ total: Int) -> String {
        isSpanish ? "\(shown) de \(total)" : "\(shown) of \(total)"
    }

    static func characterCount(_ count: Int) -> String {
        isSpanish
            ? "\(count) \(count == 1 ? "carácter" : "caracteres")"
            : "\(count) \(count == 1 ? "character" : "characters")"
    }

    static let emptyItem = t("(empty)", "(vacío)")

    // MARK: Accessibility permission

    static let axTitle = t("ClipFlow needs Accessibility permission",
                           "ClipFlow necesita permiso de Accesibilidad")
    static let axBody = t(
        """
        The item was copied to the clipboard, but ClipFlow could not paste it for you.

        Pasting works by sending a synthetic ⌘V, and macOS only allows that with Accessibility permission.

        1. Click "Open Settings"
        2. Enable the "ClipFlow" switch in the list
        3. If ClipFlow is already listed, turn it off and on again
        """,
        """
        El elemento se copió al portapapeles, pero ClipFlow no ha podido pegarlo por ti.

        El pegado funciona enviando un ⌘V simulado, y macOS solo lo permite con permiso de Accesibilidad.

        1. Pulsa "Abrir Ajustes"
        2. Activa el interruptor de "ClipFlow" en la lista
        3. Si ClipFlow ya aparece, desactívalo y vuelve a activarlo
        """
    )
    static let openSettings = t("Open Settings", "Abrir Ajustes")
    static let cancel = t("Cancel", "Cancelar")

    // MARK: OCR

    static let copyText = t("Copy text", "Copiar texto")
    static let textCopied = t("Text copied", "Texto copiado")
    static let recognizedText = t("Recognised text", "Texto reconocido")
    static let noTextFound = t("No text found", "No se encontró texto")
    static let scanningText = t("Reading text…", "Leyendo texto…")
    static let ocrNotificationTitle = t("Text copied", "Texto copiado")

    static func ocrNotificationBody(_ characters: Int) -> String {
        isSpanish
            ? "\(characters) \(characters == 1 ? "carácter" : "caracteres") en el portapapeles"
            : "\(characters) \(characters == 1 ? "character" : "characters") on the clipboard"
    }

    // MARK: Menu bar

    static let menuOpenHistory = t("Open clipboard history", "Abrir historial del portapapeles")
    static let menuScreenshot = t("Screenshot (selection)", "Captura (selección)")
    static let menuCaptureText = t("Copy text from screen…", "Copiar texto de la pantalla…")
    static let menuPreferences = t("Preferences…", "Ajustes…")
    static let menuClearHistory = t("Clear history (keep pinned)", "Vaciar historial (conservar fijados)")
    static let menuQuit = t("Quit", "Salir")

    // MARK: Preferences

    static let prefsWindowTitle = t("ClipFlow Preferences", "Ajustes de ClipFlow")
    static let prefsShortcuts = t("Shortcuts", "Atajos")
    static let prefsGeneral = t("General", "General")
    static let prefsClipboardHistory = t("Clipboard history", "Historial del portapapeles")
    static let prefsOpenHistory = t("Open history:", "Abrir historial:")
    static let prefsScreenshots = t("Screenshots", "Capturas")
    static let prefsSelection = t("Selection:", "Selección:")
    static let prefsFullScreen = t("Full screen:", "Pantalla completa:")
    static let prefsWindow = t("Window:", "Ventana:")
    static let prefsCaptureText = t("Copy text from screen:", "Copiar texto de la pantalla:")
    static let prefsShortcutWarning = t(
        "⚠️ If you use the default screenshot shortcuts (⌘⇧3, ⌘⇧4, ⌘⇧5), turn off the native macOS ones in System Settings → Keyboard → Shortcuts → Screenshots to avoid conflicts.",
        "⚠️ Si usas los atajos de captura por defecto (⌘⇧3, ⌘⇧4, ⌘⇧5), desactiva los nativos de macOS en Ajustes del Sistema → Teclado → Atajos → Capturas de pantalla para evitar conflictos."
    )
    static let prefsOpenSystemSettings = t("Open System Settings", "Abrir Ajustes del Sistema")
    static let prefsStartup = t("Startup", "Inicio")
    static let prefsLaunchAtLogin = t("Launch at login", "Abrir al iniciar sesión")
    static let prefsAbout = t("About", "Acerca de")
    static let prefsVersion = t("Version", "Versión")
    static let prefsData = t("Data", "Datos")
    static let prefsShowInFinder = t("Show in Finder", "Mostrar en el Finder")
}
