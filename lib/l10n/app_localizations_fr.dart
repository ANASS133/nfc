// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Annexe — CNIE';

  @override
  String get tabScan => 'Scanner';

  @override
  String get tabNfcCan => 'NFC CAN';

  @override
  String get tabAnnexe => 'Annexe';

  @override
  String get tabLab => 'Labo';

  @override
  String get titleScan => 'Scanner CNIE Marocaine';

  @override
  String get titleNfcCan => 'CNIE NFC — Auth CAN';

  @override
  String get titleAnnexe => 'Serveur Annexe (v1.2.0)';

  @override
  String get titleLab => 'Diagnostics & Labo';

  @override
  String get signOutTooltip => 'Se déconnecter';

  @override
  String get privacyTitle => 'Confidentialité et usage autorisé uniquement';

  @override
  String get privacyDescription =>
      'Toutes les données d\'identité restent locales en mémoire vive, ne sont jamais transmises à l\'extérieur ni enregistrées sur l\'appareil, et les champs sensibles sont masqués dans les journaux.';

  @override
  String get privacyConsentLabel =>
      'Je confirme que le titulaire de la CNIE a expressément autorisé cette lecture locale.';

  @override
  String get nfcHwChecking => 'Vérification NFC...';

  @override
  String get nfcHwEnabled => 'NFC activé et prêt';

  @override
  String get nfcHwDisabled => 'NFC désactivé';

  @override
  String get nfcHwUnsupported => 'NFC non disponible sur cet appareil';

  @override
  String get nfcHwError => 'Erreur de vérification NFC';

  @override
  String get nfcLinkIdle => 'Inactif';

  @override
  String get nfcLinkScanning => 'Écoute NFC';

  @override
  String get nfcLinkDetected => 'Carte détectée';

  @override
  String get nfcLinkConnected => 'Connectée (ISO-DEP)';

  @override
  String get nfcLinkError => 'Erreur de liaison';

  @override
  String get canStatusReady => 'Prêt';

  @override
  String get canStatusHwUnavailable => 'Lecteur indisponible';

  @override
  String get canStatusDisabled => 'Lecteur désactivé';

  @override
  String get canStatusWaitingCard => 'Posez la carte';

  @override
  String get canStatusCardNotDetected => 'Carte non détectée';

  @override
  String get canStatusInvalidCan => 'Saisissez 6 chiffres';

  @override
  String get canStatusProbing => 'Connexion à la carte';

  @override
  String get canStatusUnsupported => 'Carte non compatible';

  @override
  String get canStatusAuthRequired => 'Consentement requis';

  @override
  String get canStatusAuthenticating => 'Lecture en cours';

  @override
  String get canStatusAuthFailed => 'Code incorrect';

  @override
  String get canStatusSecureChannel => 'Connexion sécurisée';

  @override
  String get canStatusRetrieved => 'Carte lue';

  @override
  String get fieldStatusRetrieved => 'Récupéré';

  @override
  String get fieldStatusProtected => 'Protégé';

  @override
  String get fieldStatusUnsupported => 'Non disponible';

  @override
  String get fieldStatusError => 'Erreur';

  @override
  String get originNfcVerified => 'Puce vérifiée';

  @override
  String get originNfcChip => 'Puce';

  @override
  String get originNfcOcrMatch => 'Puce + Caméra';

  @override
  String get originOcr => 'Caméra';

  @override
  String get originManual => 'Modifié';

  @override
  String get genV1 => 'CNIE v1 (2008–2020)';

  @override
  String get genV2 => 'CNIE v2 électronique (2020+)';

  @override
  String get genUnknown => 'Génération inconnue';

  @override
  String get scanCameraTitle => 'Scanner par caméra';

  @override
  String get scanCameraSubtitle =>
      'Un seul bouton capture Recto et Verso hors ligne';

  @override
  String cardsDoneBadge(int count) {
    return '$count traitée(s)';
  }

  @override
  String get scanBtnFirst => 'Scanner la CNIE (1/2)';

  @override
  String get scanBtnVerso => 'Scanner le Verso (2/2)';

  @override
  String get scanBtnRecto => 'Scanner le Recto (2/2)';

  @override
  String get scanBtnNext => 'Scanner la carte suivante';

  @override
  String get importPhotos => 'Importer photos';

  @override
  String get nextCard => 'Carte suivante';

  @override
  String get rectoLabel => 'Recto (Face avant)';

  @override
  String get versoLabel => 'Verso (Face arrière)';

  @override
  String retakeTooltip(String side) {
    return 'Reprendre $side';
  }

  @override
  String get scannedFallback => 'Scanné';

  @override
  String get waitingLabel => 'En attente...';

  @override
  String inconsistenciesTitle(int count) {
    return 'Incohérences détectées ($count)';
  }

  @override
  String validationWarningsTitle(int count) {
    return 'Avertissements de validation ($count)';
  }

  @override
  String identityFieldsTitle(String source) {
    return 'Champs d\'identité ($source)';
  }

  @override
  String get identityFieldsEmptySubtitle =>
      'Scannez une CNIE ou approchez la puce NFC — les champs absents restent null';

  @override
  String get fieldCin => 'Numéro CIN';

  @override
  String get fieldFirstNameFr => 'Prénom (FR)';

  @override
  String get fieldLastNameFr => 'Nom (FR)';

  @override
  String get fieldFirstNameAr => 'Prénom (AR)';

  @override
  String get fieldLastNameAr => 'Nom (AR)';

  @override
  String get fieldBirthDate => 'Date de naissance';

  @override
  String get fieldBirthPlaceFr => 'Lieu de naissance (FR)';

  @override
  String get fieldBirthPlaceAr => 'Lieu de naissance (AR)';

  @override
  String get fieldExpiryDate => 'Date d\'expiration';

  @override
  String get fieldNationality => 'Nationalité';

  @override
  String get fieldGender => 'Sexe';

  @override
  String get fieldAddress => 'Adresse';

  @override
  String get fieldFatherName => 'Nom du père';

  @override
  String get fieldMotherName => 'Nom de la mère';

  @override
  String get fieldMrz => 'Zone MRZ (TD1 3 lignes)';

  @override
  String correctFieldTitle(String label) {
    return 'Corriger : $label';
  }

  @override
  String get leaveBlankNullHelper =>
      'Laisser vide pour définir la valeur à null.';

  @override
  String get cancel => 'Annuler';

  @override
  String get setNull => 'Effacer (null)';

  @override
  String get save => 'Enregistrer';

  @override
  String editTooltip(String label) {
    return 'Modifier $label';
  }

  @override
  String get confirmationJsonTitle => 'Confirmation et JSON normalisé';

  @override
  String get confirmationJsonSubtitle =>
      'Vérifiez et confirmez les données avant copie ou exportation (hors ligne)';

  @override
  String get confirmedBadge => 'Confirmé';

  @override
  String get unconfirmedBadge => 'Non confirmé';

  @override
  String get confirmExtractedCheckbox =>
      'J\'ai vérifié et confirmé l\'ensemble des champs extraits de la CNIE.';

  @override
  String get copyJson => 'Copier';

  @override
  String get exportJson => 'Exporter';

  @override
  String get wipeSessionData => 'Effacer';

  @override
  String get jsonCopiedSnackbar =>
      'JSON CNIE confirmé copié dans le presse-papiers';

  @override
  String exportBlockedSnackbar(String error) {
    return 'Exportation bloquée : $error';
  }

  @override
  String get nfcVerificationTitle => 'Vérification puce NFC (PACE / BAC)';

  @override
  String get startNfcScanning => 'Démarrer le scan NFC';

  @override
  String get stopNfcScanning => 'Arrêter le scan NFC';

  @override
  String get enableNfcBtn => 'Activer';

  @override
  String get fillCanFromOcr => 'Importer CAN (OCR)';

  @override
  String get fillMrzFromOcr => 'Importer MRZ (OCR)';

  @override
  String get canInputShortLabel => 'Code CAN à 6 chiffres (Recto CNIE v2)';

  @override
  String get mrzInputLabel => 'MRZ TD1 sur 3 lignes (Verso CNIE v2)';

  @override
  String get readAuthorizedNfcChip => 'Lire la puce NFC autorisée';

  @override
  String get chipPortraitTitle => 'Portrait puce (EF.DG2)';

  @override
  String get chipPortraitProtectedFallback =>
      'Protégé — nécessite une session PACE/BAC autorisée.';

  @override
  String get protocolLabel => 'Protocole';

  @override
  String get passiveAuthLabel => 'Auth. passive (EF.SOD)';

  @override
  String get chipAuthLabel => 'Authenticité puce';

  @override
  String get unknownLabel => 'Inconnu';

  @override
  String get notRunLabel => 'Non exécutée';

  @override
  String get notEvaluatedLabel => 'Non évaluée';

  @override
  String get nfcCanHwCardTitle => 'Matériel et activation NFC';

  @override
  String get nfcCanHwCardSubtitle =>
      'État en temps réel de l\'adaptateur NFC Android et de la liaison ISO-DEP';

  @override
  String get refreshNfcTooltip => 'Actualiser l\'état NFC';

  @override
  String get hwSupported => 'Matériel : Compatible';

  @override
  String get hwUnavailable => 'Matériel : Indisponible';

  @override
  String get hwChecking => 'Matériel : Vérification';

  @override
  String get nfcActiveBadge => 'NFC : Activé';

  @override
  String get nfcDisabledBadge => 'NFC : Désactivé';

  @override
  String linkBadge(String status) {
    return 'Liaison : $status';
  }

  @override
  String get openNfcSettings => 'Ouvrir les paramètres NFC Android';

  @override
  String get nfcCanCardTitle => 'Lecture sans contact';

  @override
  String get nfcCanCardSubtitle =>
      'Saisissez le code CAN à 6 chiffres imprimé au recto de la CNIE v2. Jamais journalisé.';

  @override
  String digitsCounter(int count) {
    return '$count/6 chiffres';
  }

  @override
  String get canFieldLabel => 'Code à 6 chiffres (en bas à droite)';

  @override
  String get canFieldHelper =>
      '6 chiffres exactement. Conservé en mémoire vive uniquement pendant la lecture.';

  @override
  String get clearCanTooltip => 'Effacer le CAN';

  @override
  String get showCanTooltip => 'Afficher le CAN';

  @override
  String get hideCanTooltip => 'Masquer le CAN';

  @override
  String get useOcrCan => 'Utiliser le CAN de l\'OCR';

  @override
  String get extractCanCameraOcr => 'Extraire le CAN via caméra OCR';

  @override
  String get readCnieBtn => 'Lire la carte';

  @override
  String get authenticatingCnieBtn => 'Authentification en cours…';

  @override
  String get cancelNfcScanBtn => 'Arrêter';

  @override
  String get canConsentRequiredSnack =>
      'Confirmez d\'abord le consentement explicite du titulaire.';

  @override
  String get canAppliedFromOcrSnack =>
      'Code CAN à 6 chiffres repris du scan OCR (non journalisé).';

  @override
  String get canExtractedFromOcrSnack =>
      'Code CAN à 6 chiffres extrait via caméra OCR.';

  @override
  String get canNotDetectedOcrSnack =>
      'Aucun CAN détecté par OCR. Saisissez-le manuellement depuis le recto de la CNIE v2.';

  @override
  String get realtimeStatusTitle =>
      'Statut de connexion et d\'authentification';

  @override
  String get realtimeStatusSubtitle =>
      'Vérification du protocole, canal sécurisé PACE et diagnostics d\'erreur';

  @override
  String get holdCardSteadyHint =>
      'Placez la CNIE à plat contre l\'antenne NFC et maintenez-la immobile jusqu\'à la fin.';

  @override
  String get efCardAccessLabel => 'EF.CardAccess (011C)';

  @override
  String foundBytes(int bytes) {
    return 'Trouvé ($bytes octets)';
  }

  @override
  String notFoundSw(String sw) {
    return 'Introuvable (SW $sw)';
  }

  @override
  String get paceSupportLabel => 'Support PACE';

  @override
  String get noPaceProfile => 'Aucun profil PACE annoncé';

  @override
  String get icaoAppletLabel => 'Applet ICAO eMRTD';

  @override
  String get selected9000 => 'Sélectionné (9000)';

  @override
  String notSelectedSw(String sw) {
    return 'Non sélectionné ($sw)';
  }

  @override
  String get secureMessagingLabel => 'Messagerie sécurisée';

  @override
  String get dataGroupsReadLabel => 'Groupes de données lus';

  @override
  String liveApduTraceTitle(int count) {
    return 'Trace APDU en direct (Masquée — $count)';
  }

  @override
  String get copyTrace => 'Copier trace';

  @override
  String get traceCopiedSnack =>
      'Diagnostics APDU masqués copiés (sans CAN ni données personnelles)';

  @override
  String get retrievedNfcDataTitle => 'Données d\'identité récupérées (NFC)';

  @override
  String get retrievedNfcDataSubtitle =>
      'Décodées depuis la puce authentifiée ; les champs absents restent null';

  @override
  String get sourceNfcBadge => 'Source : NFC';

  @override
  String get openIdentityResults => 'Ouvrir les résultats d\'identité';

  @override
  String get copyNfcJson => 'Copier JSON NFC';

  @override
  String get exportNfcJson => 'Exporter JSON NFC';

  @override
  String get wipeSessionBtn => 'Effacer la session';

  @override
  String get nfcJsonCopiedSnack =>
      'JSON NFC (\"source\": \"NFC\") copié dans le presse-papiers';

  @override
  String get protocolScopeTitle => 'Périmètre protocole et autorisations';

  @override
  String get protocolScopeSubtitle =>
      'Normes documentées vs restrictions officielles DGSN';

  @override
  String get protocolScopeBody =>
      '• Vérifie EF.CardAccess (011C) et l\'applet ICAO 9303 (A0000002471001) avant toute authentification — ne présume pas un passeport BAC.\n• Utilise PACE (CAN) et la messagerie sécurisée documentés pour lire EF.DG1, EF.DG2, EF.DG11 et EF.DG12.\n• Les cartes CNIE v1, applets propriétaires DGSN ou groupes EAC requièrent un SDK/autorisation officielle DGSN et ne sont jamais contournés.';

  @override
  String deskScannerTitle(int count) {
    return 'Scanner Guichet ($count)';
  }

  @override
  String get antiGlareTooltip => 'Anti-reflet (-0,6 EV)';

  @override
  String get torchTooltip => 'Lampe torche';

  @override
  String get modeAuto => 'Auto';

  @override
  String get modeManual => 'Manuel';

  @override
  String get noCameraDetected => 'Aucune caméra détectée sur cet appareil.';

  @override
  String get cameraUnavailable => 'Caméra indisponible';

  @override
  String get retryCamera => 'Réessayer';

  @override
  String get captureNow => 'Capturer';

  @override
  String get readingCnie => 'Lecture de la CNIE…';

  @override
  String get hudPlaceCard =>
      'Placez un côté de la CNIE marocaine dans le cadre.';

  @override
  String hudStepPlace(String step) {
    return '$step • Placez la carte dans le cadre';
  }

  @override
  String hudStepFill(String step) {
    return '$step • Remplissez le cadre avec la carte';
  }

  @override
  String get hudGlare =>
      'Reflet détecté — inclinez légèrement ou activez Anti-reflet';

  @override
  String get hudLowLight =>
      'Faible luminosité — éclairez mieux ou activez la torche';

  @override
  String get hudFocusing =>
      'Mise au point… touchez la carte pour verrouiller le focus';

  @override
  String hudHoldSteady(int step) {
    return 'Restez immobile… ($step/3)';
  }

  @override
  String get hudReadyTap => 'Prêt — appuyez sur Capturer';

  @override
  String get hudCapturing => 'Capture…';

  @override
  String get hudBothReady =>
      'Deux faces prêtes — confirmez puis passez à la carte suivante';

  @override
  String get hudFlipToVerso => 'Recto enregistré — retournez la carte (Verso)';

  @override
  String get hudFlipToRecto => 'Verso enregistré — retournez la carte (Recto)';

  @override
  String get hudStep1 => '1/2';

  @override
  String get hudStep2Verso => '2/2 Verso';

  @override
  String get hudStep2Recto => '2/2 Recto';

  @override
  String bannerBothCaptured(String layout, int ms) {
    return 'Deux faces capturées ($layout en $ms ms). Confirmez puis carte suivante.';
  }

  @override
  String bannerRectoCaptured(String layout) {
    return 'Recto capturé ($layout) — retournez la carte vers le Verso.';
  }

  @override
  String bannerVersoCaptured(String layout) {
    return 'Verso capturé ($layout) — retournez la carte vers le Recto.';
  }

  @override
  String bannerCardComplete(int count) {
    return 'Carte #$count terminée — placez la CNIE suivante dans le cadre.';
  }

  @override
  String get nfcChipVerifiedTitle => 'Puce NFC vérifiée (CNIE v2)';

  @override
  String nfcArmedDeskBanner(String label) {
    return 'NFC prêt ($label) — optionnel : approchez la CNIE v2 au dos de la tablette pour les données vérifiées et la photo.';
  }

  @override
  String get retryNfcTooltip => 'Réessayer lecture NFC';

  @override
  String extractedCnieDataTitle(String source) {
    return 'Données CNIE extraites ($source)';
  }

  @override
  String get confirmExtractedShort => 'Confirmer les données extraites';

  @override
  String get confirmAndNextCard => 'Confirmer et carte suivante';

  @override
  String get editJsonDebugBtn => 'Modifier / JSON / Debug';

  @override
  String get resetBtn => 'Réinitialiser';

  @override
  String get labCardInfo => 'Carte';

  @override
  String labApdu(int count) {
    return 'APDU ($count)';
  }

  @override
  String get labRoiDebug => 'Debug ROI';

  @override
  String get noCardDetectedTitle => 'Aucune carte détectée';

  @override
  String get noCardDetectedSubtitle =>
      'Lancez le scan NFC depuis l\'onglet Scanner ou NFC CAN et maintenez la CNIE contre le dos de l\'appareil.';

  @override
  String get nfcTechProfileTitle => 'Profil technique NFC & ISO-DEP';

  @override
  String get nfcTechProfileSubtitle =>
      'Métadonnées matérielles issues d\'Android NfcAdapter';

  @override
  String get isoDepCompatible => 'Compatible ISO-DEP';

  @override
  String get noIsoDep => 'Sans ISO-DEP';

  @override
  String get tagUidLabel => 'Identifiant Tag (UID)';

  @override
  String get notExposedByCard => 'Non exposé par la carte';

  @override
  String get copyUidTooltip => 'Copier UID';

  @override
  String get uidCopiedSnack => 'UID copié dans le presse-papiers';

  @override
  String get yesIso14443 => 'Oui (ISO/IEC 14443-4)';

  @override
  String get noLabel => 'Non';

  @override
  String get rfModulationLabel => 'Modulation RF';

  @override
  String get historicalBytesLabel => 'Octets historiques (Type A)';

  @override
  String get hiLayerResponseLabel => 'Réponse couche haute (Type B)';

  @override
  String get maxTransceiveLabel => 'Longueur max. d\'échange';

  @override
  String get isoDepTimeoutLabel => 'Délai ISO-DEP';

  @override
  String get extendedApduLabel => 'APDU longueur étendue';

  @override
  String get supportedLabel => 'Pris en charge';

  @override
  String get notSupportedLabel => 'Non pris en charge';

  @override
  String get defaultLabel => 'Par défaut';

  @override
  String get notAvailableLabel => 'Indisponible';

  @override
  String get nfcTechnologiesLabel => 'Technologies NFC';

  @override
  String get noneReportedLabel => 'Aucune';

  @override
  String get protocolDiscoveryTitle => 'Découverte de protocole CNIE documenté';

  @override
  String get protocolDiscoverySubtitle =>
      'Sonde ISO 7816-4 non invasive (sans contournement ni devinette)';

  @override
  String get probeBtn => 'Sonder';

  @override
  String get reProbeBtn => 'Re-sonder';

  @override
  String get probeHintIsoDep =>
      'Maintenez la CNIE contre l\'appareil et appuyez sur Sonder pour vérifier EF.CardAccess et l\'applet ICAO.';

  @override
  String get probeHintNoIsoDep =>
      'La découverte de protocole nécessite une carte compatible ISO-DEP (ISO 14443-4).';

  @override
  String get isoDepLinkActive => 'Liaison ISO-DEP active';

  @override
  String get noCardConnected => 'Aucune carte connectée';

  @override
  String get exportRedacted => 'Exporter masqué';

  @override
  String get clearApduLogTooltip => 'Effacer le journal APDU';

  @override
  String get apduLogCopiedSnack =>
      'Journal APDU masqué copié dans le presse-papiers';

  @override
  String get documentedCmdsTitle => 'Commandes lecture seule documentées';

  @override
  String get documentedCmdsSubtitle =>
      'Commandes ISO/IEC 7816-4 & ICAO 9303 sûres sans modification de la carte';

  @override
  String get customApduTitle => 'APDU lecture seule personnalisé (Hex)';

  @override
  String get customApduSubtitle =>
      'Limité aux instructions de lecture sûres (A4, B0, B1, B2, C0, CA, 84)';

  @override
  String get sendReadOnlyApdu => 'Envoyer APDU lecture seule';

  @override
  String apduExchangeLogTitle(int count) {
    return 'Journal d\'échanges APDU ($count)';
  }

  @override
  String get apduExchangeLogSubtitle =>
      'Trace hexadécimale C-APDU / R-APDU ; données sensibles masquées';

  @override
  String get newestLabel => 'Plus récents';

  @override
  String get oldestLabel => 'Plus anciens';

  @override
  String get noApduExchanged =>
      'Aucune commande APDU échangée. Connectez une carte ISO-DEP et envoyez une commande documentée.';

  @override
  String get roiDebugOverlayTitle => 'Mode Debug des zones ROI';

  @override
  String get roiDebugOverlaySubtitle =>
      'Scannez ou importez une CNIE dans l\'onglet Scanner pour visualiser et ajuster les zones ROI en direct.';

  @override
  String get resetAllTemplatesBtn =>
      'Réinitialiser les 4 modèles ROI par défaut';

  @override
  String get roiDebugHint =>
      'Touchez un cadre pour le sélectionner, glissez-le sur la carte ou ajustez les curseurs ci-dessous.';

  @override
  String get reRunRoiOcr => 'Relancer OCR ROI';

  @override
  String get saveTemplate => 'Enregistrer modèle';

  @override
  String get extractedLabel => 'Extrait';

  @override
  String get emptyParen => '(vide)';

  @override
  String annexeDemoWarning(String version) {
    return 'Contrat $version • Environnement de démonstration uniquement. Ne soumettez jamais de données réelles sur le serveur de démo.';
  }

  @override
  String get serverTrustTitle => 'Serveur et autorité CA privée';

  @override
  String get serverTrustSubtitle =>
      'Vérification TLS stricte via annexe-ca.crt intégré';

  @override
  String get untestedBadge => 'Non testé';

  @override
  String get reachableBadge => 'Accessible';

  @override
  String get unreachableBadge => 'Inaccessible';

  @override
  String get backendBaseUrlLabel => 'URL de base du serveur';

  @override
  String get testTlsConnection => 'Tester la connexion TLS (/api/auth/me)';

  @override
  String get mobileSignInTitle => 'Connexion mobile';

  @override
  String get mobileSignInSubtitle =>
      'POST /api/auth/login • Jeton Bearer stocké dans Android Keystore';

  @override
  String get usernameLabel => 'Nom d\'utilisateur';

  @override
  String get passwordLabel => 'Mot de passe';

  @override
  String get signInBtn => 'Se connecter';

  @override
  String get pwdChangeTitle => 'Changement de mot de passe requis';

  @override
  String get pwdChangeSubtitle =>
      'PUT /api/auth/password • Obligatoire avant d\'accéder aux autres routes';

  @override
  String get requiredBadge => 'Requis';

  @override
  String get currentPwdLabel => 'Mot de passe actuel / temporaire';

  @override
  String get newPwdLabel => 'Nouveau mot de passe (min. 10 caractères)';

  @override
  String get updatePwdBtn => 'Mettre à jour';

  @override
  String get signOutBtn => 'Déconnexion';

  @override
  String get signedInSubtitle => 'Connecté par jeton Bearer mobile (Keystore)';

  @override
  String get userIdLabel => 'Identifiant';

  @override
  String get officeLabel => 'Annexe administrative';

  @override
  String get tokenExpiresLabel => 'Expiration du jeton';

  @override
  String get noneLabel => 'Aucun';

  @override
  String get governorHomeTitle => 'Accueil Gouverneur';

  @override
  String get governorHomeSubtitle => 'Rôle profil uniquement (Contrat 1.1.0)';

  @override
  String get governorHomeDesc =>
      'Les comptes Gouverneur disposent actuellement de la consultation du profil, du changement de mot de passe et de la déconnexion.';

  @override
  String get territoryTitle => 'Territoire (EN LIGNE)';

  @override
  String get reloadTerritoryTooltip => 'Recharger le territoire';

  @override
  String get officesLoadedLabel => 'Annexes chargées';

  @override
  String get quartiersLoadedLabel => 'Quartiers chargés';

  @override
  String get citizensLiveTitle => 'Citoyens — Routes actives';

  @override
  String get citizenIdLabel => 'ID Citoyen';

  @override
  String get loadBtn => 'Charger';

  @override
  String get officeVersionLabel => 'Annexe / Version';

  @override
  String get newQuartierLabel => 'Nouveau quartier (PATCH /api/citizens/:id)';

  @override
  String get newAddressFrLabel => 'Nouvelle adresse (FR)';

  @override
  String get newAddressArLabel => 'Nouvelle adresse (AR)';

  @override
  String patchAddressBtn(int version) {
    return 'Mettre à jour l\'adresse (v$version)';
  }

  @override
  String get unassignedTitle => 'Demandes non assignées (Caïd)';

  @override
  String get noUnassignedRequests => 'Aucune demande non assignée.';

  @override
  String get loadNextPage => 'Page suivante';

  @override
  String get plannedSyncTitle => 'Envoi CNIE -> Serveur (Prévu v1.2.0)';

  @override
  String get plannedSyncSubtitle =>
      'Fonctionne sur Prism Mock (:4010) ; le serveur retourne 501 jusqu\'au déploiement';

  @override
  String get plannedBadge => 'Prévu';

  @override
  String get localCnieSourceLabel => 'Source CNIE locale';

  @override
  String get noCnieScannedYet => 'Aucune CNIE scannée';

  @override
  String get searchCitizensLabel =>
      'Rechercher citoyens (GET /api/citizens?q=)';

  @override
  String get searchBtn => 'Rechercher';

  @override
  String kioskLookupBtn(String cin) {
    return 'Recherche borne ($cin)';
  }

  @override
  String get optionalPhoneLabel => 'Téléphone optionnel (+2126...)';

  @override
  String get registerCitizenKiosk => 'Enregistrer citoyen borne (depuis CNIE)';

  @override
  String get registerCitizenAgent => 'Créer fiche citoyen (depuis CNIE)';

  @override
  String get kioskVisitLabel => 'Visite borne';

  @override
  String get modeCamera => 'Caméra';

  @override
  String get modeNfcCan => 'Sans contact';

  @override
  String get viewJsonBtn => 'Aperçu';

  @override
  String get moreDetailsLabel =>
      'Plus de détails (Adresse, Filiation, État civil)';

  @override
  String get technicalDetailsLabel => 'Détails techniques';

  @override
  String get tapFieldToEditHint => 'Touchez un champ pour le corriger';

  @override
  String get privacyInfoTooltip => 'Confidentialité';

  @override
  String get consentConfirmedShort => 'Consentement du citoyen confirmé';

  @override
  String get consentRequiredShort => 'Confirmer le consentement du citoyen';

  @override
  String get closeBtn => 'Fermer';

  @override
  String get labToolsTooltip => 'Support & Diagnostics';

  @override
  String get canStatusInvalidMrz => 'Informations invalides';

  @override
  String get switchToPaceMrz => 'Utiliser les infos de la carte';

  @override
  String get switchToBacMrz => 'Mode carte ancienne';

  @override
  String get switchToPaceCan => 'Utiliser le code à 6 chiffres';

  @override
  String get fillMrzFieldsFromOcr => 'Importer depuis la caméra';

  @override
  String get mrzFieldsFilledSnack => 'Champs remplis depuis le scan caméra.';

  @override
  String get mrzFieldsNotFoundSnack =>
      'Champs absents du scan caméra. Saisissez-les manuellement.';

  @override
  String get mrzDocNumberLabel => 'N° de carte';

  @override
  String get mrzBirthDateLabel => 'Date de naissance (AAAA-MM-JJ)';

  @override
  String get mrzExpiryDateLabel => 'Date d\'expiration (AAAA-MM-JJ)';

  @override
  String get fieldAddressFr => 'Adresse (FR)';

  @override
  String get fieldAddressAr => 'Adresse (AR)';

  @override
  String get fieldFatherNameFr => 'Nom du père (FR)';

  @override
  String get fieldFatherNameAr => 'Nom du père (AR)';

  @override
  String get fieldMotherNameFr => 'Nom de la mère (FR)';

  @override
  String get fieldMotherNameAr => 'Nom de la mère (AR)';

  @override
  String get fieldCivilRegNumber => 'N° d\'état civil';

  @override
  String get nfcModeCnieV2 => 'CNIE v2 (CAN / MRZ)';

  @override
  String get nfcModeAutoV1 => 'Auto NFC / CNIE v1';

  @override
  String get autoNfcTitle => 'Inspection Auto NFC / CNIE v1';

  @override
  String get autoNfcSubtitle =>
      'Détecte la carte et inspecte ses protocoles sans exiger de CAN, MRZ, caméra ou code-barres.';

  @override
  String get startAutoNfcBtn => 'Démarrer Auto NFC';

  @override
  String get autoNfcWaitingHint =>
      'Posez la carte à plat au dos de l\'appareil (aucun CAN ou MRZ requis)...';

  @override
  String get autoNfcReportTitle => 'Rapport diagnostique Auto NFC';

  @override
  String get autoNfcDiagNotIsoDep => 'Tag non compatible ISO-DEP';

  @override
  String get autoNfcDiagPaceRequired => 'CNIE v2 — PACE requis (CAN ou MRZ)';

  @override
  String get autoNfcDiagBacRequired => 'Applet ICAO — BAC requis (MRZ)';

  @override
  String get autoNfcDiagProprietaryV1 => 'CNIE v1 / Applet propriétaire';

  @override
  String get autoNfcDiagPublicDg1 => 'DG1 lisible sans authentification';

  @override
  String get autoNfcCredentialFreeLabel => 'Accès documenté sans code/MRZ';

  @override
  String get autoNfcYes => 'Oui';

  @override
  String get autoNfcNo => 'Non';

  @override
  String get autoNfcRequiredLabel => 'Justificatif ou SDK officiel requis';

  @override
  String get autoNfcTechnologiesLabel => 'Technologies NFC';

  @override
  String get autoNfcIsoDepLabel => 'Compatibilité ISO-DEP';

  @override
  String get autoNfcPublicInfoLabel => 'Infos publiques de la carte';

  @override
  String get autoNfcCardAccessLabel => 'Disponibilité EF.CardAccess';

  @override
  String get autoNfcProtocolsLabel => 'Protocoles annoncés';

  @override
  String get autoNfcStatusWordsLabel => 'Mots d\'état (Status Words)';

  @override
  String get autoNfcCopyReportBtn => 'Copier le rapport';

  @override
  String get autoNfcReportCopied =>
      'Rapport diagnostique copié (sans données personnelles).';

  @override
  String get continueOfflineNfcBtn => 'Mode NFC hors ligne';

  @override
  String get offlineModeHint =>
      'Scanner les cartes localement sans connexion au serveur';

  @override
  String get serverSettingsToggle => 'Paramètres du serveur';

  @override
  String get signInTooltip => 'Se connecter';
}
