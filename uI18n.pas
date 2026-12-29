unit uI18n;

{ i18n - tabela tlumaczen z katalogow (katalogi = zrodlo prawdy).
  DFM-y trzymaja tekst angielski; TranslateForm podmienia go wg aktywnego jezyka.
  Jezyki bez tlumaczen wracaja do angielskiego. }

interface

uses
  System.SysUtils, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.Menus, Vcl.ComCtrls;

type
  TLanguage = (lgPolish, lgEnglish, lgGerman, lgFrench, lgSpanish, lgItalian, lgCzech, lgPortuguese, lgAfrikaans);

  TTextRec = record
    EN: string;
    PL: string;
    CS: string;
    FR: string;
    DE: string;
    IT: string;
    ES: string;
    PT: string;
    AF: string;
  end;

const
  // EN-klucze rekordow nazw jezykow w TextTable; dialog wyboru jezyka czyta je przez T()
  cLanguageKeys: array[TLanguage] of string = ('Polski (Polish)', 'English', 'Deutsch (German)', 'Français (French)', 'Español (Spanish)', 'Italiano (Italian)', 'Čeština (Czech)', 'Português (Portuguese)', 'Afrikaans');

function T(const AEnglishText: string): string;
// Wszystkie tlumaczenia klucza (9 jezykow; puste = tekst EN). Do rezerwowania
// miejsca w ukladzie okna na najdluzsze tlumaczenie, niezaleznie od jezyka.
// Klucz nieznany: tablica z samym AEnglishText.
function TAllLanguages(const AEnglishText: string): TArray<string>;
procedure SetLanguage(ALang: TLanguage);
function DetectLanguage: TLanguage;
function CurrentLanguage: TLanguage;
// Dwukropek z odstepem po nim, doklejany w kodzie po etykiecie ("Nom" + ...).
// Po francusku przed dwukropkiem spacja nierozdzielajaca U+00A0, jak w
// i18n/french.tsv (tools/fr_typo.py); w innych jezykach bez spacji.
function LabelColon: string;
// Etykieta bez koncowego dwukropka i spacji przed nim (takze U+00A0, U+202F).
function StripLabelColon(const S: string): string;
procedure TranslateForm(AForm: TForm);
procedure TranslateMenuItem(M: TMenuItem);

type
  TI18nEvents = class
  public
    procedure ActiveFormChanged(Sender: TObject);
  end;

var
  gI18nEvents: TI18nEvents;

implementation

uses
  System.TypInfo, System.Variants, System.Classes,
  System.IOUtils, Winapi.Windows, uTitleBar;

const
  // BEGIN GENERATED TEXTABLE - nie edytować ręcznie, generuje tools\gen_i18n.ps1
  TextTable: array[0..1900] of TTextRec = (
    (EN: 'File'; PL: 'Plik'; CS: 'Soubor';
     FR: 'Fichier'; DE: 'Datei'; IT: 'File';
     ES: 'Archivo'; PT: 'Ficheiro'; AF: 'Lêer'),
    (EN: 'Edit'; PL: 'Edycja'; CS: 'Úpravy';
     FR: 'Édition'; DE: 'Bearbeiten'; IT: 'Modifica';
     ES: 'Editar'; PT: 'Editar'; AF: 'Wysig'),
    (EN: 'Effect Blend'; PL: 'Mieszanie efektów'; CS: 'Míchání efektů';
     FR: 'Mélange d’effets'; DE: 'Effekt-Mischung'; IT: 'Fusione effetti';
     ES: 'Mezcla de efectos'; PT: 'Mistura de efeitos'; AF: 'Effekmengsel'),
    (EN: 'View'; PL: 'Widok'; CS: 'Zobrazení';
     FR: 'Affichage'; DE: 'Ansicht'; IT: 'Visualizza';
     ES: 'Ver'; PT: 'Ver'; AF: 'Bekyk'),
    (EN: 'Analyse'; PL: 'Analiza'; CS: 'Analýza';
     FR: 'Analyse'; DE: 'Analyse'; IT: 'Analizza';
     ES: 'Analizar'; PT: 'Analisar'; AF: 'Ontleed'),
    (EN: 'Adjust'; PL: 'Korektor'; CS: 'Korekce';
     FR: 'Ajuster'; DE: 'Anpassen'; IT: 'Regola';
     ES: 'Ajustar'; PT: 'Ajustar'; AF: 'Pas aan'),
    (EN: 'Effects'; PL: 'Efekty'; CS: 'Efekty';
     FR: 'Effets'; DE: 'Effekte'; IT: 'Effetti';
     ES: 'Efectos'; PT: 'Efeitos'; AF: 'Effekte'),
    (EN: 'Print'; PL: 'Druk'; CS: 'Tisk';
     FR: 'Imprimer'; DE: 'Drucken'; IT: 'Stampa';
     ES: 'Imprimir'; PT: 'Imprimir'; AF: 'Druk'),
    (EN: 'Experimental'; PL: 'Eksperymentalne'; CS: 'Experimentální';
     FR: 'Expérimental'; DE: 'Experimentell'; IT: 'Sperimentale';
     ES: 'Experimental'; PT: 'Experimental'; AF: 'Eksperimenteel'),
    (EN: 'Distortions'; PL: 'Zniekształcenia'; CS: 'Zkreslení';
     FR: 'Distorsions'; DE: 'Verzerrungen'; IT: 'Distorsioni';
     ES: 'Distorsiones'; PT: 'Distorções'; AF: 'Verdistortings'),
    (EN: 'Amiga'; PL: 'Amiga'; CS: 'Amiga';
     FR: 'Amiga'; DE: 'Amiga'; IT: 'Amiga';
     ES: 'Amiga'; PT: 'Amiga'; AF: 'Amiga'),
    (EN: 'Help'; PL: 'Pomoc'; CS: 'Pomoc';
     FR: 'Aide'; DE: 'Hilfe'; IT: 'Aiuto';
     ES: 'Ayuda'; PT: 'Ajuda'; AF: 'Hulp'),
    (EN: 'Open...'; PL: 'Otwórz...'; CS: 'Otevřít...';
     FR: 'Ouvrir…'; DE: 'Öffnen...'; IT: 'Apri...';
     ES: 'Abrir...'; PT: 'Abrir...'; AF: 'Maak oop...'),
    (EN: 'Save as...'; PL: 'Zapisz jako...'; CS: 'Uložit jako...';
     FR: 'Enregistrer sous…'; DE: 'Speichern unter...'; IT: 'Salva con nome...';
     ES: 'Guardar como...'; PT: 'Guardar como...'; AF: 'Stoor as...'),
    (EN: 'Image info'; PL: 'Informacja o obrazie'; CS: 'Informace o obrázku';
     FR: 'Informations sur l’image'; DE: 'Bildinfo'; IT: 'Informazioni immagine';
     ES: 'Información de la imagen'; PT: 'Informações da imagem'; AF: 'Beeldinligting'),
    (EN: '(none)'; PL: '(nic)'; CS: '(žádný)';
     FR: '(Aucune image)'; DE: '(kein Bild)'; IT: '(Nessuna)';
     ES: '(Ninguna)'; PT: '(Nenhuma)'; AF: '(Geen)'),
    (EN: 'Close'; PL: 'Zamknij'; CS: 'Zavřít';
     FR: 'Fermer'; DE: 'Schließen'; IT: 'Chiudi';
     ES: 'Cerrar'; PT: 'Fechar'; AF: 'Sluit'),
    (EN: 'Preferences...'; PL: 'Preferencje...'; CS: 'Předvolby...';
     FR: 'Préférences…'; DE: 'Einstellungen...'; IT: 'Preferenze...';
     ES: 'Preferencias...'; PT: 'Preferências...'; AF: 'Voorkeure...'),
    (EN: 'Quit'; PL: 'Wyjście'; CS: 'Konec';
     FR: 'Quitter'; DE: 'Beenden'; IT: 'Esci';
     ES: 'Salir'; PT: 'Sair'; AF: 'Verlaat'),
    (EN: 'Undo'; PL: 'Cofnij'; CS: 'Zpět';
     FR: 'Annuler'; DE: 'Rückgängig'; IT: 'Annulla';
     ES: 'Deshacer'; PT: 'Anular'; AF: 'Ontdoen'),
    (EN: 'Redo'; PL: 'Ponów'; CS: 'Znovu';
     FR: 'Rétablir'; DE: 'Wiederholen'; IT: 'Ripristina';
     ES: 'Rehacer'; PT: 'Refazer'; AF: 'Herdoen'),
    (EN: 'Copy'; PL: 'Kopiuj'; CS: 'Kopírovat';
     FR: 'Copier'; DE: 'Kopieren'; IT: 'Copia';
     ES: 'Copiar'; PT: 'Copiar'; AF: 'Kopieer'),
    (EN: 'Paste'; PL: 'Wklej'; CS: 'Vložit';
     FR: 'Coller'; DE: 'Einfügen'; IT: 'Incolla';
     ES: 'Pegar'; PT: 'Colar'; AF: 'Plak'),
    (EN: 'Revert to original'; PL: 'Przywróć oryginał'; CS: 'Obnovit originál';
     FR: 'Restaurer l’original'; DE: 'Original wiederherstellen'; IT: 'Ripristina originale';
     ES: 'Restaurar original'; PT: 'Repor original'; AF: 'Herstel oorspronklike'),
    (EN: 'Clear history'; PL: 'Wyczyść historię'; CS: 'Vymazat historii';
     FR: 'Effacer l’historique'; DE: 'Verlauf löschen'; IT: 'Cancella cronologia';
     ES: 'Borrar historial'; PT: 'Limpar histórico'; AF: 'Vee geskiedenis uit'),
    (EN: 'Effect Blend...'; PL: 'Mieszanie efektów...'; CS: 'Míchání efektů...';
     FR: 'Mélange d’effets…'; DE: 'Effekt-Mischung...'; IT: 'Fusione effetti...';
     ES: 'Mezcla de efectos...'; PT: 'Mistura de efeitos...'; AF: 'Effekmengsel...'),
    (EN: 'Blend (0=A, 100=B):'; PL: 'Mieszanie (0=A, 100=B):'; CS: 'Míchání (0=A, 100=B):';
     FR: 'Mélange (0=A, 100=B) :'; DE: 'Mischung (0=A, 100=B):'; IT: 'Fusione (0=A, 100=B):';
     ES: 'Mezcla (0=A, 100=B):'; PT: 'Mistura (0=A, 100=B):'; AF: 'Mengsel (0=A, 100=B):'),
    (EN: 'Merge visible'; PL: 'Połącz widoczne'; CS: 'Sloučit viditelné';
     FR: 'Fusionner les calques visibles'; DE: 'Sichtbare zusammenführen'; IT: 'Unisci livelli visibili';
     ES: 'Combinar capas visibles'; PT: 'Unir camadas visíveis'; AF: 'Voeg sigbare lae saam'),
    (EN: 'Delete all'; PL: 'Wymaż wszystko'; CS: 'Smazat vše';
     FR: 'Supprimer tout'; DE: 'Alle löschen'; IT: 'Elimina tutto';
     ES: 'Eliminar todo'; PT: 'Eliminar tudo'; AF: 'Verwyder alles'),
    (EN: 'Zoom in'; PL: 'Powiększ'; CS: 'Přiblížit';
     FR: 'Zoom avant'; DE: 'Vergrößern'; IT: 'Zoom avanti';
     ES: 'Acercar'; PT: 'Ampliar'; AF: 'Zoem in'),
    (EN: 'Zoom out'; PL: 'Pomniejsz'; CS: 'Oddálit';
     FR: 'Zoom arrière'; DE: 'Verkleinern'; IT: 'Zoom indietro';
     ES: 'Alejar'; PT: 'Reduzir'; AF: 'Zoem uit'),
    (EN: 'Fit to window'; PL: 'Dopasuj do okna'; CS: 'Přizpůsobit oknu';
     FR: 'Adapter à la fenêtre'; DE: 'An Fenster anpassen'; IT: 'Adatta alla finestra';
     ES: 'Ajustar a la ventana'; PT: 'Ajustar à janela'; AF: 'Pas by venster'),
    (EN: '100%'; PL: '100%'; CS: '100%';
     FR: '100 %'; DE: '100%'; IT: '100%';
     ES: '100%'; PT: '100%'; AF: '100%'),
    (EN: '50%'; PL: '50%'; CS: '50%';
     FR: '50 %'; DE: '50%'; IT: '50%';
     ES: '50%'; PT: '50%'; AF: '50%'),
    (EN: '25%'; PL: '25%'; CS: '25%';
     FR: '25 %'; DE: '25%'; IT: '25%';
     ES: '25%'; PT: '25%'; AF: '25%'),
    (EN: '200%'; PL: '200%'; CS: '200%';
     FR: '200 %'; DE: '200%'; IT: '200%';
     ES: '200%'; PT: '200%'; AF: '200%'),
    (EN: '400%'; PL: '400%'; CS: '400%';
     FR: '400 %'; DE: '400%'; IT: '400%';
     ES: '400%'; PT: '400%'; AF: '400%'),
    (EN: 'Histogram...'; PL: 'Histogram...'; CS: 'Histogram...';
     FR: 'Histogramme…'; DE: 'Histogramm...'; IT: 'Istogramma...';
     ES: 'Histograma...'; PT: 'Histograma...'; AF: 'Histogram...'),
    (EN: 'Equalise histogram...'; PL: 'Wyrównanie histogramu...'; CS: 'Vyrovnat histogram...';
     FR: 'Égaliser l’histogramme…'; DE: 'Histogramm ausgleichen...'; IT: 'Equalizza istogramma...';
     ES: 'Ecualizar histograma...'; PT: 'Equalizar histograma...'; AF: 'Egaliseer histogram...'),
    (EN: 'Mirror horizontally'; PL: 'Lustro poziome'; CS: 'Zrcadlit vodorovně';
     FR: 'Retourner horizontalement'; DE: 'Horizontal spiegeln'; IT: 'Rifletti orizzontalmente';
     ES: 'Voltear horizontalmente'; PT: 'Espelhar horizontalmente'; AF: 'Spieël horisontaal'),
    (EN: 'Mirror vertically'; PL: 'Lustro pionowe'; CS: 'Zrcadlit svisle';
     FR: 'Retourner verticalement'; DE: 'Vertikal spiegeln'; IT: 'Rifletti verticalmente';
     ES: 'Voltear verticalmente'; PT: 'Espelhar verticalmente'; AF: 'Spieël vertikaal'),
    (EN: 'Rotate left'; PL: 'Obrót w lewo'; CS: 'Otočit doleva';
     FR: 'Pivoter à gauche'; DE: 'Nach links drehen'; IT: 'Ruota a sinistra';
     ES: 'Girar a la izquierda'; PT: 'Rodar para a esquerda'; AF: 'Draai links'),
    (EN: 'Rotate right'; PL: 'Obrót w prawo'; CS: 'Otočit doprava';
     FR: 'Pivoter à droite'; DE: 'Nach rechts drehen'; IT: 'Ruota a destra';
     ES: 'Girar a la derecha'; PT: 'Rodar para a direita'; AF: 'Draai regs'),
    (EN: 'Straighten scan...'; PL: 'Prostuj skan...'; CS: 'Narovnat sken...';
     FR: 'Redresser le scan…'; DE: 'Scan begradigen...'; IT: 'Raddrizza scansione...';
     ES: 'Enderezar escaneo...'; PT: 'Endireitar digitalização...'; AF: 'Maak skandering reguit...'),
    (EN: 'Contrast...'; PL: 'Kontrast...'; CS: 'Kontrast...';
     FR: 'Contraste…'; DE: 'Kontrast...'; IT: 'Contrasto...';
     ES: 'Contraste...'; PT: 'Contraste...'; AF: 'Kontras...'),
    (EN: 'Brightness...'; PL: 'Jasność...'; CS: 'Jas...';
     FR: 'Luminosité…'; DE: 'Helligkeit...'; IT: 'Luminosità...';
     ES: 'Brillo...'; PT: 'Luminosidade...'; AF: 'Helderheid...'),
    (EN: 'Gamma correction...'; PL: 'Korekcja gamma...'; CS: 'Korekce gama...';
     FR: 'Correction gamma…'; DE: 'Gamma-Korrektur...'; IT: 'Correzione gamma...';
     ES: 'Corrección gamma...'; PT: 'Correção de gama...'; AF: 'Gamma-korreksie...'),
    (EN: 'Levels...'; PL: 'Poziomy...'; CS: 'Úrovně...';
     FR: 'Niveaux…'; DE: 'Tonwertkorrektur...'; IT: 'Livelli...';
     ES: 'Niveles...'; PT: 'Níveis...'; AF: 'Vlakke...'),
    (EN: 'White balance...'; PL: 'Balans bieli...'; CS: 'Vyvážení bílé...';
     FR: 'Balance des blancs…'; DE: 'Weißabgleich...'; IT: 'Bilanciamento del bianco...';
     ES: 'Balance de blancos...'; PT: 'Balanço de brancos...'; AF: 'Witbalans...'),
    (EN: 'Sharpen...'; PL: 'Wyostrzenie...'; CS: 'Doostřit...';
     FR: 'Netteté…'; DE: 'Schärfen...'; IT: 'Nitidezza...';
     ES: 'Enfocar...'; PT: 'Nitidez...'; AF: 'Verskerp...'),
    (EN: 'Vivid...'; PL: 'Soczystość...'; CS: 'Živé barvy...';
     FR: 'Éclat…'; DE: 'Brillant...'; IT: 'Vividezza...';
     ES: 'Intensificar...'; PT: 'Vividez...'; AF: 'Lewendigheid...'),
    (EN: 'Photo enhancement...'; PL: 'Wzmocnienie zdjęcia...'; CS: 'Vylepšení fotografie...';
     FR: 'Amélioration photo…'; DE: 'Fotoverstärkung...'; IT: 'Miglioramento fotografico...';
     ES: 'Mejora fotográfica...'; PT: 'Melhoria fotográfica...'; AF: 'Fotoverbetering...'),
    (EN: 'Crop...'; PL: 'Przycięcie...'; CS: 'Oříznout...';
     FR: 'Recadrer…'; DE: 'Zuschneiden...'; IT: 'Ritaglia...';
     ES: 'Recortar...'; PT: 'Recortar...'; AF: 'Sny uit...'),
    (EN: 'Resize...'; PL: 'Zmiana rozmiaru...'; CS: 'Změnit velikost...';
     FR: 'Redimensionner…'; DE: 'Größe ändern...'; IT: 'Ridimensiona...';
     ES: 'Redimensionar...'; PT: 'Redimensionar...'; AF: 'Verander grootte...'),
    (EN: 'Colourise...'; PL: 'Kolorowanie...'; CS: 'Kolorovat...';
     FR: 'Coloriser…'; DE: 'Einfärben...'; IT: 'Colorizza...';
     ES: 'Colorear...'; PT: 'Colorir...'; AF: 'Kleur in...'),
    (EN: 'HSB balance...'; PL: 'Balans HSB...'; CS: 'HSB vyvážení...';
     FR: 'Équilibre HSB…'; DE: 'HSB-Gleichgewicht...'; IT: 'Bilanciamento HSB...';
     ES: 'Balance HSB...'; PT: 'Balanço HSB...'; AF: 'HSB-balans...'),
    (EN: 'Solarise...'; PL: 'Solaryzacja...'; CS: 'Solarizace...';
     FR: 'Solariser…'; DE: 'Solarisieren...'; IT: 'Solarizza...';
     ES: 'Solarizar...'; PT: 'Solarizar...'; AF: 'Solariseer...'),
    (EN: 'Duotone...'; PL: 'Dwukolor...'; CS: 'Duotón...';
     FR: 'Duotone…'; DE: 'Duoton...'; IT: 'Duotono...';
     ES: 'Duotono...'; PT: 'Duotom...'; AF: 'Duotoon...'),
    (EN: 'Sepia...'; PL: 'Sepia...'; CS: 'Sépie...';
     FR: 'Sépia…'; DE: 'Sepia...'; IT: 'Seppia...';
     ES: 'Sepia...'; PT: 'Sépia...'; AF: 'Sepia...'),
    (EN: 'Cyanotype'; PL: 'Cyjanotypia'; CS: 'Kyanotypie';
     FR: 'Cyanotypie'; DE: 'Cyanotypie'; IT: 'Cianotipia';
     ES: 'Cianotipia'; PT: 'Cianotipia'; AF: 'Sianotipe'),
    (EN: 'Salt print'; PL: 'Fotografia solna'; CS: 'Solný tisk';
     FR: 'Tirage au sel'; DE: 'Salzdruck'; IT: 'Stampa ai sali';
     ES: 'Impresión a la sal'; PT: 'Impressão a sal'; AF: 'Soutdruk'),
    (EN: 'X-Ray'; PL: 'Rentgen'; CS: 'Rentgen';
     FR: 'Rayons X'; DE: 'Röntgen'; IT: 'Raggi X';
     ES: 'Rayos X'; PT: 'Raios X'; AF: 'X-strale'),
    (EN: 'False-colour infrared'; PL: 'Podczerwień fałszywobarwna'; CS: 'Falešné barvy IR';
     FR: 'Infrarouge en fausses couleurs'; DE: 'Falschfarben-Infrarot'; IT: 'Infrarosso a falsi colori';
     ES: 'Infrarrojo en falso color'; PT: 'Infravermelho em falsas cores'; AF: 'Valskleur-infrarooi'),
    (EN: 'Night vision'; PL: 'Noktowizor'; CS: 'Noční vidění';
     FR: 'Vision nocturne'; DE: 'Nachtsicht'; IT: 'Visione notturna';
     ES: 'Visión nocturna'; PT: 'Visão noturna'; AF: 'Nagvisie'),
    (EN: 'Orton'; PL: 'Orton'; CS: 'Orton';
     FR: 'Orton'; DE: 'Orton'; IT: 'Orton';
     ES: 'Orton'; PT: 'Orton'; AF: 'Orton'),
    (EN: 'Black & white...'; PL: 'Czarno-biały...'; CS: 'Černobíle...';
     FR: 'Noir et blanc…'; DE: 'Schwarz & Weiß...'; IT: 'Bianco e nero...';
     ES: 'Blanco y negro...'; PT: 'Preto e branco...'; AF: 'Swart en wit...'),
    (EN: 'Greyscale'; PL: 'Szarość'; CS: 'Odstíny šedi';
     FR: 'Niveaux de gris'; DE: 'Graustufen'; IT: 'Scala di grigi';
     ES: 'Escala de grises'; PT: 'Escala de cinzentos'; AF: 'Grysskaal'),
    (EN: 'Negative'; PL: 'Negatyw'; CS: 'Negativ';
     FR: 'Négatif'; DE: 'Negativ'; IT: 'Negativo';
     ES: 'Negativo'; PT: 'Negativo'; AF: 'Negatief'),
    (EN: 'Film grain...'; PL: 'Ziarno filmowe...'; CS: 'Zrno filmu...';
     FR: 'Grain argentique…'; DE: 'Filmkorn...'; IT: 'Grana della pellicola...';
     ES: 'Grano de película...'; PT: 'Grão de película...'; AF: 'Filmkorrel...'),
    (EN: 'Oil paint...'; PL: 'Obraz olejny...'; CS: 'Olejomalba...';
     FR: 'Peinture à l’huile…'; DE: 'Ölgemälde...'; IT: 'Pittura a olio...';
     ES: 'Pintura al óleo...'; PT: 'Pintura a óleo...'; AF: 'Olieverf...'),
    (EN: 'Charcoal...'; PL: 'Węgiel...'; CS: 'Uhel...';
     FR: 'Fusain…'; DE: 'Kohlezeichnung...'; IT: 'Carboncino...';
     ES: 'Carboncillo...'; PT: 'Carvão...'; AF: 'Houtskool...'),
    (EN: 'Blur...'; PL: 'Rozmycie...'; CS: 'Rozmazání...';
     FR: 'Flou…'; DE: 'Weichzeichner...'; IT: 'Sfocatura...';
     ES: 'Desenfoque...'; PT: 'Desfocar...'; AF: 'Vervaag...'),
    (EN: 'Emboss...'; PL: 'Wytłaczanie...'; CS: 'Reliéf...';
     FR: 'Estampage…'; DE: 'Prägen...'; IT: 'Rilievo...';
     ES: 'Relieve...'; PT: 'Relevo...'; AF: 'Reliëf...'),
    (EN: 'Pixelate...'; PL: 'Pikselizacja...'; CS: 'Pixelace...';
     FR: 'Pixeliser…'; DE: 'Pixelieren...'; IT: 'Pixelizza...';
     ES: 'Pixelar...'; PT: 'Pixelizar...'; AF: 'Pikseleer...'),
    (EN: 'Vignette...'; PL: 'Winietowanie...'; CS: 'Vinětace...';
     FR: 'Vignette…'; DE: 'Vignette...'; IT: 'Vignettatura...';
     ES: 'Viñeta...'; PT: 'Vinheta...'; AF: 'Vignet...'),
    (EN: 'Posterise...'; PL: 'Posteryzacja...'; CS: 'Posterizace...';
     FR: 'Postériser…'; DE: 'Posterisieren...'; IT: 'Posterizza...';
     ES: 'Posterizar...'; PT: 'Posterizar...'; AF: 'Posteriseer...'),
    (EN: 'Edge detection...'; PL: 'Detekcja krawędzi...'; CS: 'Detekce hran...';
     FR: 'Détection des contours…'; DE: 'Kantenerkennung...'; IT: 'Rilevamento bordi...';
     ES: 'Detección de bordes...'; PT: 'Deteção de contornos...'; AF: 'Randopsporing...'),
    (EN: 'Linocut...'; PL: 'Linoryt...'; CS: 'Linoryt...';
     FR: 'Linogravure…'; DE: 'Linolschnitt...'; IT: 'Linoleografia...';
     ES: 'Linograbado...'; PT: 'Linogravura...'; AF: 'Linosnee...'),
    (EN: 'Engraving...'; PL: 'Grawerowanie...'; CS: 'Rytina...';
     FR: 'Gravure…'; DE: 'Gravur...'; IT: 'Incisione...';
     ES: 'Grabado...'; PT: 'Gravura...'; AF: 'Gravering...'),
    (EN: 'Crosshatch...'; PL: 'Krzyżowanie...'; CS: 'Křížové šrafování...';
     FR: 'Hachures…'; DE: 'Schraffur...'; IT: 'Tratteggio incrociato...';
     ES: 'Tramado cruzado...'; PT: 'Hachura cruzada...'; AF: 'Kruisarsering...'),
    (EN: 'Halftone...'; PL: 'Rosnące kropki...'; CS: 'Půltón...';
     FR: 'Tramage…'; DE: 'Wachsende Punkte...'; IT: 'Mezzitoni...';
     ES: 'Semitonos...'; PT: 'Meios-tons...'; AF: 'Halftoon...'),
    (EN: 'Stipple...'; PL: 'Kropkowanie...'; CS: 'Tečkování...';
     FR: 'Pointillisme…'; DE: 'Punktierung...'; IT: 'Puntinatura...';
     ES: 'Punteado...'; PT: 'Pontilhado...'; AF: 'Stippeling...'),
    (EN: 'Dice...'; PL: 'Kostkowanie...'; CS: 'Kostky...';
     FR: 'Dés…'; DE: 'Würfel...'; IT: 'Dadi...';
     ES: 'Dados...'; PT: 'Dados...'; AF: 'Dobbelstene...'),
    (EN: 'Multicolour screen print...'; PL: 'Sitodruk wielobarwny...'; CS: 'Vícebarevný sítotisk...';
     FR: 'Sérigraphie multicolore…'; DE: 'Mehrfarbiger Siebdruck...'; IT: 'Serigrafia multicolore...';
     ES: 'Serigrafía multicolor...'; PT: 'Serigrafia multicolor...'; AF: 'Veelkleurige sifdruk...'),
    (EN: 'Screen print...'; PL: 'Sitodruk...'; CS: 'Sítotisk...';
     FR: 'Sérigraphie…'; DE: 'Siebdruck...'; IT: 'Serigrafia...';
     ES: 'Serigrafía...'; PT: 'Serigrafia...'; AF: 'Sifdruk...'),
    (EN: 'Barrel distortion...'; PL: 'Dystorsja...'; CS: 'Soudkové zkreslení...';
     FR: 'Distorsion en barillet…'; DE: 'Tonnenverzerrung...'; IT: 'Distorsione a barilotto...';
     ES: 'Distorsión de barril...'; PT: 'Distorção de barril...'; AF: 'Vatvervorming...'),
    (EN: 'Arc distortion...'; PL: 'Dystorsja łukowa...'; CS: 'Obloukové zkreslení...';
     FR: 'Distorsion en arc…'; DE: 'Bogenverzerrung...'; IT: 'Distorsione ad arco...';
     ES: 'Distorsión de arco...'; PT: 'Distorção em arco...'; AF: 'Boogvervorming...'),
    (EN: 'Swirl...'; PL: 'Wir...'; CS: 'Víření...';
     FR: 'Tourbillon…'; DE: 'Wirbel...'; IT: 'Vortice...';
     ES: 'Remolino...'; PT: 'Redemoinho...'; AF: 'Draaikolk...'),
    (EN: 'Water ripple...'; PL: 'Fale wodne...'; CS: 'Vodní vlnění...';
     FR: 'Ondulation…'; DE: 'Wasserwelle...'; IT: 'Increspatura dell''acqua...';
     ES: 'Ondulación del agua...'; PT: 'Ondulação da água...'; AF: 'Waterrimpeling...'),
    (EN: 'Polar distortion...'; PL: 'Zniekształcenie biegunowe...'; CS: 'Polární zkreslení...';
     FR: 'Distorsion polaire…'; DE: 'Polarverzerrung...'; IT: 'Distorsione polare...';
     ES: 'Distorsión polar...'; PT: 'Distorção polar...'; AF: 'Polêre vervorming...'),
    (EN: 'Workbench 1.x palette (OCS)'; PL: 'Paleta Workbench 1.x (OCS)'; CS: 'Paleta Workbench 1.x (OCS)';
     FR: 'Palette Workbench 1.x (OCS)'; DE: 'Workbench 1.x Palette (OCS)'; IT: 'Tavolozza Workbench 1.x (OCS)';
     ES: 'Paleta Workbench 1.x (OCS)'; PT: 'Paleta Workbench 1.x (OCS)'; AF: 'Workbench 1.x-palet (OCS)'),
    (EN: 'Workbench 2.x/3.x palette'; PL: 'Paleta Workbench 2.x/3.x'; CS: 'Paleta Workbench 2.x/3.x';
     FR: 'Palette Workbench 2.x/3.x'; DE: 'Workbench 2.x/3.x Palette'; IT: 'Tavolozza Workbench 2.x/3.x';
     ES: 'Paleta Workbench 2.x/3.x'; PT: 'Paleta Workbench 2.x/3.x'; AF: 'Workbench 2.x/3.x-palet'),
    (EN: 'OCS 32-colour palette...'; PL: 'Paleta OCS 32 kolory...'; CS: 'OCS 32barevná paleta...';
     FR: 'Palette OCS 32 couleurs…'; DE: 'OCS 32-Farben-Palette...'; IT: 'Tavolozza OCS a 32 colori...';
     ES: 'Paleta OCS de 32 colores...'; PT: 'Paleta OCS de 32 cores...'; AF: 'OCS 32-kleurpalet...'),
    (EN: 'EHB 64-colour palette...'; PL: 'Paleta EHB 64 kolory...'; CS: 'EHB 64barevná paleta...';
     FR: 'Palette EHB 64 couleurs…'; DE: 'EHB 64-Farben-Palette...'; IT: 'Tavolozza EHB a 64 colori...';
     ES: 'Paleta EHB de 64 colores...'; PT: 'Paleta EHB de 64 cores...'; AF: 'EHB 64-kleurpalet...'),
    (EN: 'AGA 256-colour palette...'; PL: 'Paleta AGA 256 kolorów...'; CS: 'AGA 256barevná paleta...';
     FR: 'Palette AGA 256 couleurs…'; DE: 'AGA 256-Farben-Palette...'; IT: 'Tavolozza AGA a 256 colori...';
     ES: 'Paleta AGA de 256 colores...'; PT: 'Paleta AGA de 256 cores...'; AF: 'AGA 256-kleurpalet...'),
    (EN: 'Workbench 256-colour palette...'; PL: 'Paleta Workbench 256 kolorów...'; CS: 'Workbench 256barevná paleta...';
     FR: 'Palette Workbench 256 couleurs…'; DE: 'Workbench 256-Farben-Palette...'; IT: 'Tavolozza Workbench a 256 colori...';
     ES: 'Paleta Workbench de 256 colores...'; PT: 'Paleta Workbench de 256 cores...'; AF: 'Workbench 256-kleurpalet...'),
    (EN: 'MagicWB palette (8 colours)...'; PL: 'Paleta MagicWB (8 kolorów)...'; CS: 'MagicWB paleta (8 barev)...';
     FR: 'Palette MagicWB (8 couleurs)…'; DE: 'MagicWB-Palette (8 Farben)...'; IT: 'Tavolozza MagicWB (8 colori)...';
     ES: 'Paleta MagicWB (8 colores)...'; PT: 'Paleta MagicWB (8 cores)...'; AF: 'MagicWB-palet (8 kleure)...'),
    (EN: 'About'; PL: 'O programie'; CS: 'O programu';
     FR: 'À propos'; DE: 'Über'; IT: 'Informazioni';
     ES: 'Acerca de'; PT: 'Acerca de'; AF: 'Aangaande'),
    (EN: 'Open an image file'; PL: 'Otwórz plik obrazu'; CS: 'Otevřít soubor s obrázkem';
     FR: 'Ouvrir un fichier image'; DE: 'Bilddatei öffnen'; IT: 'Apri un file immagine';
     ES: 'Abrir un archivo de imagen'; PT: 'Abrir um ficheiro de imagem'; AF: 'Maak ''n beeldlêer oop'),
    (EN: 'Save image under a new name'; PL: 'Zapisz obraz pod nową nazwą'; CS: 'Uložit obrázek pod novým názvem';
     FR: 'Enregistrer l’image sous un nouveau nom'; DE: 'Bild unter neuem Namen speichern'; IT: 'Salva l''immagine con un nuovo nome';
     ES: 'Guardar la imagen con un nombre nuevo'; PT: 'Guardar a imagem com um novo nome'; AF: 'Stoor die beeld onder ''n nuwe naam'),
    (EN: 'Show image details'; PL: 'Pokaż szczegóły obrazu'; CS: 'Zobrazit podrobnosti obrázku';
     FR: 'Afficher les informations sur l’image'; DE: 'Bilddetails anzeigen'; IT: 'Mostra informazioni sull''immagine';
     ES: 'Mostrar información de la imagen'; PT: 'Mostrar informações da imagem'; AF: 'Wys beeldinligting'),
    (EN: 'Close current image'; PL: 'Zamknij bieżący obraz'; CS: 'Zavřít aktuální obrázek';
     FR: 'Fermer l’image actuelle'; DE: 'Aktuelles Bild schließen'; IT: 'Chiudi l''immagine corrente';
     ES: 'Cerrar la imagen actual'; PT: 'Fechar a imagem atual'; AF: 'Sluit die huidige beeld'),
    (EN: 'Program settings'; PL: 'Ustawienia programu'; CS: 'Nastavení programu';
     FR: 'Paramètres du programme'; DE: 'Programmeinstellungen'; IT: 'Impostazioni del programma';
     ES: 'Configuración del programa'; PT: 'Definições do programa'; AF: 'Programinstellings'),
    (EN: 'Quit the program'; PL: 'Wyjście z programu'; CS: 'Ukončit program';
     FR: 'Quitter le programme'; DE: 'Programm beenden'; IT: 'Esci dal programma';
     ES: 'Salir del programa'; PT: 'Sair do programa'; AF: 'Verlaat die program'),
    (EN: 'Undo last operation'; PL: 'Cofnij ostatnią operację'; CS: 'Zpět poslední operaci';
     FR: 'Annuler la dernière opération'; DE: 'Letzten Schritt rückgängig machen'; IT: 'Annulla l''ultima operazione';
     ES: 'Deshacer la última operación'; PT: 'Anular a última operação'; AF: 'Ontdoen die laaste bewerking'),
    (EN: 'Redo undone operation'; PL: 'Ponów cofniętą operację'; CS: 'Znovu vrácenou operaci';
     FR: 'Rétablir la dernière opération annulée'; DE: 'Rückgängig gemachten Schritt wiederholen'; IT: 'Ripristina l''operazione annullata';
     ES: 'Rehacer la última operación deshecha'; PT: 'Refazer a última operação anulada'; AF: 'Herdoen die ontdane bewerking'),
    (EN: 'Copy image to clipboard'; PL: 'Kopiuj obraz do schowka'; CS: 'Kopírovat obrázek do schránky';
     FR: 'Copier l’image dans le presse-papiers'; DE: 'Bild in Zwischenablage kopieren'; IT: 'Copia l''immagine negli appunti';
     ES: 'Copiar la imagen al portapapeles'; PT: 'Copiar a imagem para a área de transferência'; AF: 'Kopieer die beeld na die knipbord'),
    (EN: 'Paste image from clipboard'; PL: 'Wklej obraz ze schowka'; CS: 'Vložit obrázek ze schránky';
     FR: 'Coller l’image du presse-papiers'; DE: 'Bild aus Zwischenablage einfügen'; IT: 'Incolla l''immagine dagli appunti';
     ES: 'Pegar la imagen del portapapeles'; PT: 'Colar a imagem da área de transferência'; AF: 'Plak die beeld vanaf die knipbord'),
    (EN: 'Returns to the image from the file or the clipboard; can be undone'; PL: 'Wraca do obrazu z pliku albo ze schowka; można to cofnąć'; CS: 'Obnoví obrázek ze souboru nebo ze schránky; lze to vrátit zpět';
     FR: 'Revient à l’image du fichier ou du presse-papiers ; peut être annulé'; DE: 'Kehrt zum Bild aus der Datei oder der Zwischenablage zurück; lässt sich rückgängig machen'; IT: 'Torna all''immagine del file o degli appunti; si può annullare';
     ES: 'Vuelve a la imagen del archivo o del portapapeles; se puede deshacer'; PT: 'Volta à imagem do ficheiro ou da área de transferência; pode ser anulado'; AF: 'Keer terug na die beeld uit die lêer of die knipbord; kan ontdoen word'),
    (EN: 'Clear operation history - irreversible'; PL: 'Usuń historię operacji — nieodwracalne'; CS: 'Vymazat historii operací - nevratné';
     FR: 'Effacer l’historique des opérations - irréversible'; DE: 'Operationsverlauf löschen - nicht umkehrbar'; IT: 'Cancella la cronologia delle operazioni - irreversibile';
     ES: 'Borrar el historial de operaciones - irreversible'; PT: 'Limpar o histórico de operações - irreversível'; AF: 'Vee die bewerkingsgeskiedenis uit - onomkeerbaar'),
    (EN: 'Blend two effects with a slider'; PL: 'Łączy dwa efekty za pomocą suwaka'; CS: 'Míchání dvou efektů posuvníkem';
     FR: 'Mélanger deux effets à l’aide d’un curseur'; DE: 'Zwei Effekte mit Schieberegler mischen'; IT: 'Fondi due effetti con un cursore';
     ES: 'Mezclar dos efectos mediante un control deslizante'; PT: 'Misturar dois efeitos com um controlo deslizante'; AF: 'Meng twee effekte met ''n skuifbalk'),
    (EN: 'Čeština (Czech)'; PL: 'Čeština (czeski)'; CS: 'Čeština';
     FR: 'Čeština (Tchèque)'; DE: 'Čeština (Tschechisch)'; IT: 'Čeština (Ceco)';
     ES: 'Čeština (Checo)'; PT: 'Čeština (Tcheco)'; AF: 'Čeština (Tsjeggies)'),
    (EN: 'Português (Portuguese)'; PL: 'Português (portugalski)'; CS: 'Português (Portugalština)';
     FR: 'Português (Portugais)'; DE: 'Português (Portugiesisch)'; IT: 'Português (Portoghese)';
     ES: 'Português (Portugués)'; PT: 'Português'; AF: 'Português (Portugees)'),
    (EN: 'Afrikaans'; PL: 'Afrikaans (afrykanerski)'; CS: 'Afrikaans';
     FR: 'Afrikaans'; DE: 'Afrikaans'; IT: 'Afrikaans';
     ES: 'Afrikaans (Afrikáans)'; PT: 'Afrikaans'; AF: 'Afrikaans'),
    (EN: 'Zoom in view'; PL: 'Powiększ widok'; CS: 'Přiblížit zobrazení';
     FR: 'Agrandir l’affichage'; DE: 'Bild vergrößern'; IT: 'Ingrandisci la visualizzazione';
     ES: 'Acercar la vista'; PT: 'Ampliar a visualização'; AF: 'Zoem in op die beeld'),
    (EN: 'Zoom out view'; PL: 'Pomniejsz widok'; CS: 'Oddálit zobrazení';
     FR: 'Réduire l’affichage'; DE: 'Bild verkleinern'; IT: 'Riduci la visualizzazione';
     ES: 'Alejar la vista'; PT: 'Reduzir a visualização'; AF: 'Zoem uit op die beeld'),
    (EN: 'Fit image to window'; PL: 'Dopasuj obraz do okna'; CS: 'Přizpůsobit obrázek oknu';
     FR: 'Adapter l’image à la fenêtre'; DE: 'Bild an Fenster anpassen'; IT: 'Adatta l''immagine alla finestra';
     ES: 'Ajustar la imagen a la ventana'; PT: 'Ajustar a imagem à janela'; AF: 'Pas die beeld by die venster'),
    (EN: 'View at 1:1 scale'; PL: 'Podgląd w skali 1:1'; CS: 'Zobrazit v měřítku 1:1';
     FR: 'Afficher l’image à l’échelle 1:1'; DE: 'Bild im Maßstab 1:1 anzeigen'; IT: 'Visualizza in scala 1:1';
     ES: 'Ver a escala 1:1'; PT: 'Visualizar à escala 1:1'; AF: 'Wys teen 1:1-skaal'),
    (EN: 'View at 50% scale'; PL: 'Podgląd w skali 50%'; CS: 'Zobrazit v měřítku 50%';
     FR: 'Afficher l’image à l’échelle 50 %'; DE: 'Bild im Maßstab 50% anzeigen'; IT: 'Visualizza al 50%';
     ES: 'Ver al 50%'; PT: 'Visualizar a 50%'; AF: 'Wys teen 50%-skaal'),
    (EN: 'View at 25% scale'; PL: 'Podgląd w skali 25%'; CS: 'Zobrazit v měřítku 25%';
     FR: 'Afficher l’image à l’échelle 25 %'; DE: 'Bild im Maßstab 25% anzeigen'; IT: 'Visualizza al 25%';
     ES: 'Ver al 25%'; PT: 'Visualizar a 25%'; AF: 'Wys teen 25%-skaal'),
    (EN: 'View at 200% scale'; PL: 'Podgląd w skali 200%'; CS: 'Zobrazit v měřítku 200%';
     FR: 'Afficher l’image à l’échelle 200 %'; DE: 'Bild im Maßstab 200% anzeigen'; IT: 'Visualizza al 200%';
     ES: 'Ver al 200%'; PT: 'Visualizar a 200%'; AF: 'Wys teen 200%-skaal'),
    (EN: 'View at 400% scale'; PL: 'Podgląd w skali 400%'; CS: 'Zobrazit v měřítku 400%';
     FR: 'Afficher l’image à l’échelle 400 %'; DE: 'Bild im Maßstab 400% anzeigen'; IT: 'Visualizza al 400%';
     ES: 'Ver al 400%'; PT: 'Visualizar a 400%'; AF: 'Wys teen 400%-skaal'),
    (EN: 'Show colour histogram'; PL: 'Pokazuje histogram kolorów'; CS: 'Zobrazit barevný histogram';
     FR: 'Afficher l’histogramme des couleurs'; DE: 'Farbhistogramm anzeigen'; IT: 'Mostra l''istogramma dei colori';
     ES: 'Mostrar el histograma de colores'; PT: 'Mostrar o histograma de cores'; AF: 'Wys kleurhistogram'),
    (EN: 'Equalise histogram - improve contrast'; PL: 'Wyrównaj histogram — popraw kontrast'; CS: 'Vyrovnat histogram - zlepšit kontrast';
     FR: 'Égaliser l’histogramme - améliorer le contraste'; DE: 'Histogramm ausgleichen - Kontrast verbessern'; IT: 'Equalizza l''istogramma - migliora il contrasto';
     ES: 'Ecualizar el histograma - mejorar el contraste'; PT: 'Equalizar o histograma - melhorar o contraste'; AF: 'Egaliseer histogram - verbeter kontras'),
    (EN: 'Flip image horizontally'; PL: 'Odbija obraz w poziomie'; CS: 'Převrátit obrázek vodorovně';
     FR: 'Retourner l’image horizontalement'; DE: 'Bild horizontal spiegeln'; IT: 'Rifletti l''immagine orizzontalmente';
     ES: 'Voltear la imagen horizontalmente'; PT: 'Espelhar a imagem horizontalmente'; AF: 'Spieël die beeld horisontaal'),
    (EN: 'Flip image vertically'; PL: 'Odbija obraz w pionie'; CS: 'Převrátit obrázek svisle';
     FR: 'Retourner l’image verticalement'; DE: 'Bild vertikal spiegeln'; IT: 'Rifletti l''immagine verticalmente';
     ES: 'Voltear la imagen verticalmente'; PT: 'Espelhar a imagem verticalmente'; AF: 'Spieël die beeld vertikaal'),
    (EN: 'Rotate image 90 degrees left'; PL: 'Obraca obraz o 90° w lewo'; CS: 'Otočit obrázek o 90° doleva';
     FR: 'Pivoter l’image de 90° vers la gauche'; DE: 'Bild 90° nach links drehen'; IT: 'Ruota l''immagine di 90° a sinistra';
     ES: 'Girar la imagen 90 grados a la izquierda'; PT: 'Rodar a imagem 90 graus para a esquerda'; AF: 'Draai die beeld 90 grade links'),
    (EN: 'Rotate image 90 degrees right'; PL: 'Obraca obraz o 90° w prawo'; CS: 'Otočit obrázek o 90° doprava';
     FR: 'Pivoter l’image de 90° vers la droite'; DE: 'Bild 90° nach rechts drehen'; IT: 'Ruota l''immagine di 90° a destra';
     ES: 'Girar la imagen 90 grados a la derecha'; PT: 'Rodar a imagem 90 graus para a direita'; AF: 'Draai die beeld 90 grade regs'),
    (EN: 'Rotate image 180 degrees'; PL: 'Obraca obraz o 180°'; CS: 'Otočit obrázek o 180°';
     FR: 'Pivoter l’image de 180°'; DE: 'Bild 180° drehen'; IT: 'Ruota l''immagine di 180°';
     ES: 'Girar la imagen 180 grados'; PT: 'Rodar a imagem 180 graus'; AF: 'Draai die beeld 180 grade'),
    (EN: 'Straighten scan - rotate up to +/- 10 degrees with auto-crop'; PL: 'Prostuj skan — obrót o +/- 10 stopni z automatycznym przycinaniem'; CS: 'Narovnat sken - otočení až +/-10° s auto-oříznutím';
     FR: 'Redresser le scan - rotation jusqu’à +/- 10° avec recadrage automatique'; DE: 'Scan begradigen - bis +/- 10 Grad mit automatischem Zuschnitt'; IT: 'Raddrizza la scansione - ruota fino a +/- 10° con ritaglio automatico';
     ES: 'Enderezar escaneo: girar hasta +/- 10 grados con recorte automático'; PT: 'Endireitar digitalização - rodar até +/- 10 graus com recorte automático'; AF: 'Maak skandering reguit - draai tot +/- 10 grade met outomatiese uitsny'),
    (EN: 'Adjust contrast'; PL: 'Zmienia kontrast'; CS: 'Upravit kontrast';
     FR: 'Régler le contraste'; DE: 'Kontrast einstellen'; IT: 'Regola il contrasto';
     ES: 'Ajustar el contraste'; PT: 'Ajustar o contraste'; AF: 'Pas kontras aan'),
    (EN: 'Adjust brightness'; PL: 'Zmienia jasność'; CS: 'Upravit jas';
     FR: 'Régler la luminosité'; DE: 'Helligkeit einstellen'; IT: 'Regola la luminosità';
     ES: 'Ajustar el brillo'; PT: 'Ajustar a luminosidade'; AF: 'Pas helderheid aan'),
    (EN: 'Gamma correction'; PL: 'Korekcja gamma'; CS: 'Korekce gama';
     FR: 'Correction gamma'; DE: 'Gamma-Korrektur'; IT: 'Correzione gamma';
     ES: 'Corrección gamma'; PT: 'Correção de gama'; AF: 'Gamma-korreksie'),
    (EN: 'Set black point, gamma and white point - full tonal control'; PL: 'Czarny punkt, gamma i biały punkt — pełna kontrola tonalna'; CS: 'Nastavit černý bod, gama a bílý bod - plná tonální kontrola';
     FR: 'Définir le point noir, le gamma et le point blanc - contrôle tonal complet'; DE: 'Schwarzpunkt, Gamma und Weißpunkt einstellen - volle Tonwertkontrolle'; IT: 'Imposta punto di nero, gamma e punto di bianco - controllo tonale completo';
     ES: 'Ajustar punto negro, gamma y punto blanco: control tonal completo'; PT: 'Definir ponto de preto, gama e ponto de branco - controlo tonal completo'; AF: 'Stel swartpunt, gamma en witpunt in - volledige toonbeheer'),
    (EN: 'White balance - colour temperature correction'; PL: 'Balans bieli — korekcja temperatury barwowej'; CS: 'Vyvážení bílé - korekce barevné teploty';
     FR: 'Balance des blancs - correction de la température de couleur'; DE: 'Weißabgleich - Farbtemperatur korrigieren'; IT: 'Bilanciamento del bianco - correzione della temperatura colore';
     ES: 'Balance de blancos: corrección de la temperatura de color'; PT: 'Balanço de brancos - correção da temperatura da cor'; AF: 'Witbalans - kleurtemperatuurkorreksie'),
    (EN: 'Sharpen image'; PL: 'Wyostrza obraz'; CS: 'Doostřit obrázek';
     FR: 'Accentuer la netteté de l’image'; DE: 'Bild schärfen'; IT: 'Aumenta la nitidezza dell''immagine';
     ES: 'Enfocar la imagen'; PT: 'Aumentar a nitidez da imagem'; AF: 'Verskerp die beeld'),
    (EN: 'Vivid - saturated, vibrant colours'; PL: 'Soczystość — nasycone, żywe kolory'; CS: 'Živé barvy - syté, zářivé barvy';
     FR: 'Éclat - couleurs saturées et vives'; DE: 'Brillant - gesättigte, lebendige Farben'; IT: 'Vividezza - colori saturi e brillanti';
     ES: 'Intensificar: colores vivos y saturados'; PT: 'Vividez - cores vivas e saturadas'; AF: 'Lewendigheid - versadigde, lewendige kleure'),
    (EN: 'Photo enhancement (Multiply)'; PL: 'Wzmocnienie zdjęcia (Multiply)'; CS: 'Vylepšení fotografie (Násobení)';
     FR: 'Amélioration photo (Multiplier)'; DE: 'Fotoverstärkung (Multiplizieren)'; IT: 'Miglioramento fotografico (Moltiplica)';
     ES: 'Mejora fotográfica (Multiplicar)'; PT: 'Melhoria fotográfica (Multiplicar)'; AF: 'Fotoverbetering (Vermenigvuldig)'),
    (EN: 'Crop image'; PL: 'Przytnij obraz'; CS: 'Oříznout obrázek';
     FR: 'Recadrer l’image'; DE: 'Bild zuschneiden'; IT: 'Ritaglia l''immagine';
     ES: 'Recortar la imagen'; PT: 'Recortar a imagem'; AF: 'Sny die beeld uit'),
    (EN: 'Resize image'; PL: 'Zmienia rozmiar obrazu'; CS: 'Změnit velikost obrázku';
     FR: 'Redimensionner l’image'; DE: 'Bildgröße ändern'; IT: 'Ridimensiona l''immagine';
     ES: 'Redimensionar la imagen'; PT: 'Redimensionar a imagem'; AF: 'Verander die grootte van die beeld'),
    (EN: 'Tint image with selected colour'; PL: 'Koloruje obraz wybranym kolorem'; CS: 'Obarvit obrázek vybranou barvou';
     FR: 'Teinter l’image avec la couleur sélectionnée'; DE: 'Bild mit ausgewählter Farbe einfärben'; IT: 'Colorizza l''immagine con il colore selezionato';
     ES: 'Tenir la imagen con el color seleccionado'; PT: 'Colorir a imagem com a cor selecionada'; AF: 'Kleur die beeld met die gekose kleur in'),
    (EN: 'Adjust brightness, saturation and hue'; PL: 'Zmienia jasność, nasycenie i odcień'; CS: 'Upravit jas, sytost a odstín';
     FR: 'Régler la luminosité, la saturation et la teinte'; DE: 'Helligkeit, Sättigung und Farbton einstellen'; IT: 'Regola luminosità, saturazione e tonalità';
     ES: 'Ajustar brillo, saturación y tono'; PT: 'Ajustar luminosidade, saturação e tonalidade'; AF: 'Pas helderheid, versadiging en tint aan'),
    (EN: 'Solarise - invert bright tones'; PL: 'Solaryzacja — odwrócenie jasnych tonów światła'; CS: 'Solarizace - invertovat světlé tóny';
     FR: 'Solariser - inverser les tons clairs'; DE: 'Solarisieren - helle Töne invertieren'; IT: 'Solarizza - inverti i toni chiari';
     ES: 'Solarizar: invertir los tonos claros'; PT: 'Solarizar - inverter os tons claros'; AF: 'Solariseer - keer ligte kleure om'),
    (EN: 'Two-colour effect - shadows and highlights'; PL: 'Dwukolorowy efekt — cienie i światła'; CS: 'Dvoubarevný efekt - stíny a světla';
     FR: 'Effet bicolore - ombres et hautes lumières'; DE: 'Zweifarbeneffekt - Schatten und Lichter'; IT: 'Effetto a due colori - ombre e luci';
     ES: 'Efecto de dos colores: sombras y luces'; PT: 'Efeito de duas cores - sombras e realces'; AF: 'Tweekleur-effek - skaduwees en hoogtepunte'),
    (EN: 'Sepia - warm brown monochrome'; PL: 'Sepia — ciepły brązowy monochromat'; CS: 'Sépie - teplá hnědá monochromie';
     FR: 'Sépia - monochrome brun chaud'; DE: 'Sepia - warmes Braun-Monochrom'; IT: 'Seppia - monocromatico marrone caldo';
     ES: 'Sepia: monocromo marrón cálido'; PT: 'Sépia - monocromático castanho quente'; AF: 'Sepia - warm bruin monochroom'),
    (EN: 'Cyanotype - blue monochrome'; PL: 'Cyjanotypia — niebieski monochromat'; CS: 'Kyanotypie - modrá monochromie';
     FR: 'Cyanotypie - monochrome bleu'; DE: 'Cyanotypie - blaues Monochrom'; IT: 'Cianotipia - monocromatico blu';
     ES: 'Cianotipia: monocromo azul'; PT: 'Cianotipia - monocromático azul'; AF: 'Sianotipe - blou monochroom'),
    (EN: 'Salt print - warm brown'; PL: 'Fotografia solna — ciepły brąz'; CS: 'Solný tisk - teplá hnědá';
     FR: 'Tirage au sel - brun chaud'; DE: 'Salzdruck - warmes Braun'; IT: 'Stampa ai sali - marrone caldo';
     ES: 'Impresión a la sal: marrón cálido'; PT: 'Impressão a sal - castanho quente'; AF: 'Soutdruk - warm bruin'),
    (EN: 'X-Ray - inverted colours'; PL: 'Rentgen — odwrócone kolory'; CS: 'Rentgen - invertované barvy';
     FR: 'Rayons X - couleurs inversées'; DE: 'Röntgen - invertierte Farben'; IT: 'Raggi X - colori invertiti';
     ES: 'Rayos X: colores invertidos'; PT: 'Raios X - cores invertidas'; AF: 'X-strale - omgekeerde kleure'),
    (EN: 'False-colour IR - channel swap, red plants, blue sky'; PL: 'Fałszywe kolory IR — zamiana kanałów, czerwone rośliny, błękitne niebo'; CS: 'Falešné barvy IR - prohození kanálů, červené rostliny, modrá obloha';
     FR: 'Infrarouge en fausses couleurs - permutation des canaux, végétation rouge, ciel bleu'; DE: 'Falschfarben-IR - Kanaltausch, rote Pflanzen, blauer Himmel'; IT: 'Infrarosso a falsi colori - scambio dei canali, vegetazione rossa, cielo blu';
     ES: 'Infrarrojo en falso color: intercambio de canales, vegetación roja, cielo azul'; PT: 'Infravermelho em falsas cores - troca de canais, vegetação vermelha, céu azul'; AF: 'Valskleur-infrarooi - kanaalomruiling, rooi plante, blou lug'),
    (EN: 'Night vision - greyscale + green phosphor'; PL: 'Nocne widzenie — szarość i zielony fosfor'; CS: 'Noční vidění - šedá + zelený fosfor';
     FR: 'Vision nocturne - niveaux de gris + phosphore vert'; DE: 'Nachtsicht - Graustufen + grünes Phosphor'; IT: 'Visione notturna - scala di grigi + fosforo verde';
     ES: 'Visión nocturna: escala de grises + fósforo verde'; PT: 'Visão noturna - escala de cinzentos + fósforo verde'; AF: 'Nagvisie - grysskaal + groen fosfor'),
    (EN: 'Thermal - false-colour view'; PL: 'Termiczny — obraz w fałszywych kolorach'; CS: 'Termální - falešné barvy';
     FR: 'Thermique - affichage en fausses couleurs'; DE: 'Thermal - Falschfarben-Ansicht'; IT: 'Termico - visualizzazione a falsi colori';
     ES: 'Térmico: visualización en falso color'; PT: 'Térmico - visualização em falsas cores'; AF: 'Termies - valskleur-aansig'),
    (EN: 'Orton - blurred glow, dreamy mood'; PL: 'Efekt Ortona — rozmyta poświata, bajkowy nastrój'; CS: 'Orton - rozmazaná záře, snová nálada';
     FR: 'Orton - halo flou, atmosphère onirique'; DE: 'Orton - weicher Leuchteffekt, verträumte Stimmung'; IT: 'Orton - bagliore sfocato, atmosfera sognante';
     ES: 'Orton: resplandor difuso, ambiente onírico'; PT: 'Orton - brilho difuso, atmosfera onírica'; AF: 'Orton - sagte gloed, droomagtige atmosfeer'),
    (EN: 'Convert to B&W with dither option'; PL: 'Konwersja do czerni i bieli z opcją roztrząsania'; CS: 'Převést na ČB s možností ditheringu';
     FR: 'Convertir en noir et blanc avec option de tramage'; DE: 'In Schwarz & Weiß umwandeln mit Dither-Option'; IT: 'Converti in bianco e nero con opzione di retinatura';
     ES: 'Convertir a blanco y negro con opción de tramado'; PT: 'Converter para preto e branco com opção de meios-tons'; AF: 'Skakel na swart en wit om met halftoon-opsie'),
    (EN: 'Convert to greyscale'; PL: 'Konwersja do skali szarości'; CS: 'Převést na odstíny šedi';
     FR: 'Convertir en niveaux de gris'; DE: 'In Graustufen umwandeln'; IT: 'Converti in scala di grigi';
     ES: 'Convertir a escala de grises'; PT: 'Converter para escala de cinzentos'; AF: 'Skakel na grysskaal om'),
    (EN: 'Invert colours - negative'; PL: 'Odwrócone kolory — negatyw'; CS: 'Invertovat barvy - negativ';
     FR: 'Inverser les couleurs - négatif'; DE: 'Farben invertieren - Negativ'; IT: 'Inverti i colori - negativo';
     ES: 'Invertir colores - negativo'; PT: 'Inverter cores - negativo'; AF: 'Keer kleure om - negatief'),
    (EN: 'Add film grain - random noise'; PL: 'Dodaje ziarno filmowe'; CS: 'Přidat zrno filmu - náhodný šum';
     FR: 'Ajouter un grain argentique - bruit aléatoire'; DE: 'Filmkorn hinzufügen - zufälliges Rauschen'; IT: 'Aggiungi grana della pellicola - rumore casuale';
     ES: 'Añadir grano de película - ruido aleatorio'; PT: 'Adicionar grão de película - ruído aleatório'; AF: 'Voeg filmkorrel by - ewekansige geraas'),
    (EN: 'Oil paint - brush simulation'; PL: 'Efekt olejny — symulacja pędzla'; CS: 'Olejomalba - simulace štětce';
     FR: 'Peinture à l’huile - simulation de pinceau'; DE: 'Ölgemälde - Pinselsimulation'; IT: 'Pittura a olio - simulazione del pennello';
     ES: 'Pintura al óleo - simulación de pincel'; PT: 'Pintura a óleo - simulação de pincel'; AF: 'Olieverf - kwassimulasie'),
    (EN: 'Charcoal - charcoal drawing simulation'; PL: 'Węgiel — symulacja rysunku węglowego'; CS: 'Uhel - simulace kresby uhlem';
     FR: 'Fusain - simulation de dessin au fusain'; DE: 'Kohlezeichnung - Simulation von Kohlezeichnung'; IT: 'Carboncino - simulazione di disegno a carboncino';
     ES: 'Carboncillo - simulación de dibujo al carboncillo'; PT: 'Carvão - simulação de desenho a carvão'; AF: 'Houtskool - houtskooltekensimulasie'),
    (EN: 'Blur image'; PL: 'Rozmycie obrazu'; CS: 'Rozmazat obrázek';
     FR: 'Flouter l’image'; DE: 'Bild weichzeichnen'; IT: 'Sfoca l''immagine';
     ES: 'Desenfocar la imagen'; PT: 'Desfocar a imagem'; AF: 'Vervaag die beeld'),
    (EN: 'Emboss - relief'; PL: 'Efekt wypukłości — relief'; CS: 'Reliéf';
     FR: 'Estampage - relief'; DE: 'Prägen - Relief'; IT: 'Rilievo';
     ES: 'Relieve'; PT: 'Relevo'; AF: 'Reliëf'),
    (EN: 'Pixelate - mosaic effect'; PL: 'Pikselizacja — efekt mozaiki'; CS: 'Pixelace - mozaikový efekt';
     FR: 'Pixeliser - effet mosaïque'; DE: 'Pixelieren - Mosaikeffekt'; IT: 'Pixelizza - effetto mosaico';
     ES: 'Pixelar - efecto mosaico'; PT: 'Pixelizar - efeito de mosaico'; AF: 'Pikseleer - mosaïekeffek'),
    (EN: 'Vignette - darken edges'; PL: 'Winietowanie — przyciemnianie krawędzi'; CS: 'Vinětace - ztmavení okrajů';
     FR: 'Vignette - assombrir les bords'; DE: 'Vignette - Ränder abdunkeln'; IT: 'Vignettatura - scurisci i bordi';
     ES: 'Viñeta - oscurecer los bordes'; PT: 'Vinheta - escurecer as margens'; AF: 'Vignet - verdonker die rande'),
    (EN: 'Posterise - reduce colour count'; PL: 'Posteryzacja — redukcja liczby kolorów'; CS: 'Posterizace - snížit počet barev';
     FR: 'Postériser - réduire le nombre de couleurs'; DE: 'Posterisieren - Farbanzahl reduzieren'; IT: 'Posterizza - riduci il numero di colori';
     ES: 'Posterizar - reducir el número de colores'; PT: 'Posterizar - reduzir o número de cores'; AF: 'Posteriseer - verminder die aantal kleure'),
    (EN: 'Edge detection - sketch effect'; PL: 'Detekcja krawędzi — efekt szkicu'; CS: 'Detekce hran - efekt skici';
     FR: 'Détection des contours - effet esquisse'; DE: 'Kantenerkennung - Skizzen-Effekt'; IT: 'Rilevamento bordi - effetto schizzo';
     ES: 'Detección de bordes - efecto de boceto'; PT: 'Deteção de contornos - efeito de esboço'; AF: 'Randopsporing - sketseffek'),
    (EN: 'Linocut - sharp B&W contrast'; PL: 'Linoryt — ostry, czarno-biały kontrast'; CS: 'Linoryt - ostrý ČB kontrast';
     FR: 'Linogravure - fort contraste noir et blanc'; DE: 'Linolschnitt - scharfer S/W-Kontrast'; IT: 'Linoleografia - forte contrasto in bianco e nero';
     ES: 'Linograbado - fuerte contraste en blanco y negro'; PT: 'Linogravura - forte contraste a preto e branco'; AF: 'Linosnee - sterk swart-en-wit-kontras'),
    (EN: 'Engraving - line engraving simulation'; PL: 'Grawerowanie — symulacja linii rytowniczych'; CS: 'Rytina - simulace rytiny';
     FR: 'Gravure - simulation de gravure'; DE: 'Gravur - Linienstich-Simulation'; IT: 'Incisione - simulazione di incisione a linee';
     ES: 'Grabado - simulación de grabado lineal'; PT: 'Gravura - simulação de gravura em linhas'; AF: 'Gravering - simulasie van lyngravering'),
    (EN: 'Crosshatch lines at two angles'; PL: 'Krzyżowanie linii pod dwoma kątami'; CS: 'Křížové šrafování pod dvěma úhly';
     FR: 'Hachures - hachures croisées à deux angles'; DE: 'Schraffur - Kreuzschraffur in zwei Winkeln'; IT: 'Tratteggio incrociato a due angolazioni';
     ES: 'Tramado cruzado en dos ángulos'; PT: 'Hachura cruzada em dois ângulos'; AF: 'Kruisarsering teen twee hoeke'),
    (EN: 'Halftone - growing dots based on brightness'; PL: 'Kropki o wielkości zależnej od jasności'; CS: 'Půltón - rostoucí body podle jasu';
     FR: 'Tramage - points de taille variable selon la luminosité'; DE: 'Punkte, deren Größe von der Helligkeit abhängt'; IT: 'Mezzitoni - punti di dimensione variabile in base alla luminosità';
     ES: 'Semitonos - puntos de tamaño variable según el brillo'; PT: 'Meios-tons - pontos de tamanho variável conforme a luminosidade'; AF: 'Halftoon - groeiende kolletjies volgens helderheid'),
    (EN: 'Stipple - dot density based on brightness'; PL: 'Kropkowanie — gęstość kropek zależnie od jasności'; CS: 'Tečkování - hustota bodů podle jasu';
     FR: 'Pointillisme - densité des points selon la luminosité'; DE: 'Punktierung - Punktedichte basierend auf Helligkeit'; IT: 'Puntinatura - densità dei punti in base alla luminosità';
     ES: 'Punteado - densidad de puntos según el brillo'; PT: 'Pontilhado - densidade de pontos conforme a luminosidade'; AF: 'Stippeling - puntdigtheid volgens helderheid'),
    (EN: 'Dice - dice eyes pattern'; PL: 'Kostkowanie — oczka kostki do gry'; CS: 'Kostky - vzor ok kostek';
     FR: 'Dés - motif en points de dés'; DE: 'Würfel - Würfelaugen-Muster'; IT: 'Dadi - motivo con punti da dado';
     ES: 'Dados - patrón de puntos de dados'; PT: 'Dados - padrão de pontos de dado'; AF: 'Dobbelstene - dobbelsteenpatroon'),
    (EN: 'Multicolour screen print — CMYK sets or any two of 18 inks'; PL: 'Sitodruk wielobarwny — zestawy CMYK albo dowolne dwie z 18 farb'; CS: 'Vícebarevný sítotisk — sady CMYK nebo libovolné dvě z 18 barev';
     FR: 'Sérigraphie multicolore — jeux CMYK ou deux encres au choix parmi 18'; DE: 'Mehrfarbiger Siebdruck — CMYK-Sätze oder zwei beliebige von 18 Farben'; IT: 'Serigrafia multicolore — serie CMYK o due inchiostri qualsiasi tra 18';
     ES: 'Serigrafía multicolor — juegos CMYK o dos tintas cualesquiera de 18'; PT: 'Serigrafia multicolor — conjuntos CMYK ou quaisquer duas de 18 tintas'; AF: 'Veelkleurige sifdruk — CMYK-stelle of enige twee van 18 inkte'),
    (EN: 'Single-colour screen print - greyscale + halftone on background'; PL: 'Sitodruk jednokolorowy — skala szarości i raster półtonowy na tle'; CS: 'Jednobarevný sítotisk - šedá + půltón na pozadí';
     FR: 'Sérigraphie monochrome - niveaux de gris + tramage sur fond'; DE: 'Einfarbiger Siebdruck - Graustufen + Raster auf Hintergrund'; IT: 'Serigrafia monocromatica - scala di grigi + mezzitoni sullo sfondo';
     ES: 'Serigrafía monocromática - escala de grises + semitonos sobre el fondo'; PT: 'Serigrafia monocromática - escala de cinzentos + meios-tons sobre o fundo'; AF: 'Enkelkleur-sifdruk - grysskaal + halftoon op agtergrond'),
    (EN: 'Barrel / pincushion distortion'; PL: 'Zniekształcenie beczkowate / poduszkowe'; CS: 'Soudkové / poduškové zkreslení';
     FR: 'Distorsion en barillet / en coussinet'; DE: 'Tonnen- / Kissenverzerrung'; IT: 'Distorsione a barilotto / cuscinetto';
     ES: 'Distorsión de barril / cojín'; PT: 'Distorção de barril / almofada'; AF: 'Vat- / kussingvervorming'),
    (EN: 'Arc distortion - bend image'; PL: 'Zniekształcenie łukowe — zginanie obrazu'; CS: 'Obloukové zkreslení - prohnout obrázek';
     FR: 'Distorsion en arc - courber l’image'; DE: 'Bogenverzerrung - Bild biegen'; IT: 'Distorsione ad arco - incurva l''immagine';
     ES: 'Distorsión de arco - curvar la imagen'; PT: 'Distorção em arco - curvar a imagem'; AF: 'Boogvervorming - buig die beeld'),
    (EN: 'Swirl - twist image'; PL: 'Wir — skręcenie obrazu'; CS: 'Víření - zkroutit obrázek';
     FR: 'Tourbillon - déformer l’image en spirale'; DE: 'Wirbel - Bild verwirbeln'; IT: 'Vortice - ruota l''immagine a spirale';
     ES: 'Remolino - retorcer la imagen'; PT: 'Redemoinho - torcer a imagem'; AF: 'Draaikolk - draai die beeld'),
    (EN: 'Water ripple effect'; PL: 'Fale wodne'; CS: 'Vodní vlnění';
     FR: 'Effet d’ondulation'; DE: 'Wasserwellen-Effekt'; IT: 'Effetto increspatura dell''acqua';
     ES: 'Efecto de ondulación del agua'; PT: 'Efeito de ondulação da água'; AF: 'Waterrimpel-effek'),
    (EN: 'Polar distortion - little planet, tunnel, kaleidoscope'; PL: 'Zniekształcenia biegunowe — mała planeta, tunel, kalejdoskop'; CS: 'Polární zkreslení - malá planeta, tunel, kaleidoskop';
     FR: 'Distorsion polaire - petite planète, tunnel, kaléidoscope'; DE: 'Polarverzerrung - kleiner Planet, Tunnel, Kaleidoskop'; IT: 'Distorsione polare - piccolo pianeta, tunnel, caleidoscopio';
     ES: 'Distorsión polar - pequeño planeta, túnel, caleidoscopio'; PT: 'Distorção polar - pequeno planeta, túnel, caleidoscópio'; AF: 'Polêre vervorming - klein planeet, tonnel, kaleidoskoop'),
    (EN: '4-colour palette - Workbench 1.x (OCS)'; PL: 'Paleta 4 kolorów — Workbench 1.x (OCS)'; CS: '4barevná paleta - Workbench 1.x (OCS)';
     FR: 'Palette 4 couleurs - Workbench 1.x (OCS)'; DE: '4-Farben-Palette - Workbench 1.x (OCS)'; IT: 'Tavolozza a 4 colori - Workbench 1.x (OCS)';
     ES: 'Paleta de 4 colores - Workbench 1.x (OCS)'; PT: 'Paleta de 4 cores - Workbench 1.x (OCS)'; AF: '4-kleurpalet - Workbench 1.x (OCS)'),
    (EN: '4-colour palette - Workbench 2.x/3.x'; PL: 'Paleta 4 kolorów — Workbench 2.x/3.x'; CS: '4barevná paleta - Workbench 2.x/3.x';
     FR: 'Palette 4 couleurs - Workbench 2.x/3.x'; DE: '4-Farben-Palette - Workbench 2.x/3.x'; IT: 'Tavolozza a 4 colori - Workbench 2.x/3.x';
     ES: 'Paleta de 4 colores - Workbench 2.x/3.x'; PT: 'Paleta de 4 cores - Workbench 2.x/3.x'; AF: '4-kleurpalet - Workbench 2.x/3.x'),
    (EN: '32-colour palette (4x4x2) - OCS'; PL: 'Paleta 32 kolorów (4x4x2) — OCS'; CS: '32barevná paleta (4x4x2) - OCS';
     FR: 'Palette 32 couleurs (4×4×2) - OCS'; DE: '32-Farben-Palette (4x4x2) - OCS'; IT: 'Tavolozza a 32 colori (4x4x2) - OCS';
     ES: 'Paleta de 32 colores (4x4x2) - OCS'; PT: 'Paleta de 32 cores (4x4x2) - OCS'; AF: '32-kleurpalet (4x4x2) - OCS'),
    (EN: '64-colour palette (4x4x4) - EHB'; PL: 'Paleta 64 kolorów (4x4x4) — EHB'; CS: '64barevná paleta (4x4x4) - EHB';
     FR: 'Palette 64 couleurs (4×4×4) - EHB'; DE: '64-Farben-Palette (4x4x4) - EHB'; IT: 'Tavolozza a 64 colori (4x4x4) - EHB';
     ES: 'Paleta de 64 colores (4x4x4) - EHB'; PT: 'Paleta de 64 cores (4x4x4) - EHB'; AF: '64-kleurpalet (4x4x4) - EHB'),
    (EN: '256-colour palette - AGA'; PL: 'Paleta 256 kolorów — AGA'; CS: '256barevná paleta - AGA';
     FR: 'Palette 256 couleurs - AGA'; DE: '256-Farben-Palette - AGA'; IT: 'Tavolozza a 256 colori - AGA';
     ES: 'Paleta de 256 colores - AGA'; PT: 'Paleta de 256 cores - AGA'; AF: '256-kleurpalet - AGA'),
    (EN: '256-colour palette - Workbench 3.x'; PL: 'Paleta 256 kolorów — Workbench 3.x'; CS: '256barevná paleta - Workbench 3.x';
     FR: 'Palette 256 couleurs - Workbench 3.x'; DE: '256-Farben-Palette - Workbench 3.x'; IT: 'Tavolozza a 256 colori - Workbench 3.x';
     ES: 'Paleta de 256 colores - Workbench 3.x'; PT: 'Paleta de 256 cores - Workbench 3.x'; AF: '256-kleurpalet - Workbench 3.x'),
    (EN: '8-colour palette - MagicWB (MUI)'; PL: 'Paleta 8 kolorów — MagicWB (MUI)'; CS: '8barevná paleta - MagicWB (MUI)';
     FR: 'Palette 8 couleurs - MagicWB (MUI)'; DE: '8-Farben-Palette - MagicWB (MUI)'; IT: 'Tavolozza a 8 colori - MagicWB (MUI)';
     ES: 'Paleta de 8 colores - MagicWB (MUI)'; PT: 'Paleta de 8 cores - MagicWB (MUI)'; AF: '8-kleurpalet - MagicWB (MUI)'),
    (EN: 'Fotografista'; PL: 'Fotografista'; CS: 'Fotografista';
     FR: 'Fotografista'; DE: 'Fotografista'; IT: 'Fotografista';
     ES: 'Fotografista'; PT: 'Fotografista'; AF: 'Fotografista'),
    (EN: 'No image'; PL: 'Brak obrazu'; CS: 'Žádný obrázek';
     FR: 'Aucune image'; DE: 'Kein Bild'; IT: 'Nessuna immagine';
     ES: 'Sin imagen'; PT: 'Sem imagem'; AF: 'Geen beeld'),
    (EN: 'OK'; PL: 'OK'; CS: 'OK';
     FR: 'OK'; DE: 'OK'; IT: 'OK';
     ES: 'Aceptar'; PT: 'OK'; AF: 'OK'),
    (EN: 'Cancel'; PL: 'Anuluj'; CS: 'Zrušit';
     FR: 'Annuler'; DE: 'Abbrechen'; IT: 'Annulla';
     ES: 'Cancelar'; PT: 'Cancelar'; AF: 'Kanselleer'),
    (EN: 'Preview'; PL: 'Podgląd'; CS: 'Náhled';
     FR: 'Aperçu'; DE: 'Vorschau'; IT: 'Anteprima';
     ES: 'Vista previa'; PT: 'Pré-visualização'; AF: 'Voorskou'),
    (EN: 'Show preview'; PL: 'Pokaż podgląd'; CS: 'Zobrazit náhled';
     FR: 'Afficher l’aperçu'; DE: 'Vorschau anzeigen'; IT: 'Mostra anteprima';
     ES: 'Mostrar vista previa'; PT: 'Mostrar pré-visualização'; AF: 'Wys voorskou'),
    (EN: 'Apply and close'; PL: 'Zastosuj i zamknij'; CS: 'Použít a zavřít';
     FR: 'Appliquer et fermer'; DE: 'Übernehmen und schließen'; IT: 'Applica e chiudi';
     ES: 'Aplicar y cerrar'; PT: 'Aplicar e fechar'; AF: 'Pas toe en sluit'),
    (EN: 'Close without applying'; PL: 'Zamknij bez stosowania'; CS: 'Zavřít bez použití';
     FR: 'Fermer sans appliquer'; DE: 'Ohne Übernehmen schließen'; IT: 'Chiudi senza applicare';
     ES: 'Cerrar sin aplicar'; PT: 'Fechar sem aplicar'; AF: 'Sluit sonder om toe te pas'),
    (EN: 'Photo editor'; PL: 'Edytor zdjęć'; CS: 'Fotografický editor';
     FR: 'Éditeur de photos'; DE: 'Bildbearbeitung'; IT: 'Editor fotografico';
     ES: 'Editor de fotografías'; PT: 'Editor de fotografias'; AF: 'Fotoredigeerder'),
    (EN: 'Build'; PL: 'Kompilacja'; CS: 'Build';
     FR: 'Build'; DE: 'Build'; IT: 'Build';
     ES: 'Compilación'; PT: 'Compilação'; AF: 'Bou'),
    (EN: 'Width (px):'; PL: 'Szerokość (px):'; CS: 'Šířka (px):';
     FR: 'Largeur (px) :'; DE: 'Breite (px):'; IT: 'Larghezza (px):';
     ES: 'Ancho (px):'; PT: 'Largura (px):'; AF: 'Breedte (px):'),
    (EN: 'Height (px):'; PL: 'Wysokość (px):'; CS: 'Výška (px):';
     FR: 'Hauteur (px) :'; DE: 'Höhe (px):'; IT: 'Altezza (px):';
     ES: 'Alto (px):'; PT: 'Altura (px):'; AF: 'Hoogte (px):'),
    (EN: 'Apply resize'; PL: 'Zastosuj zmianę rozmiaru'; CS: 'Použít změnu velikosti';
     FR: 'Appliquer le redimensionnement'; DE: 'Größenänderung übernehmen'; IT: 'Applica ridimensionamento';
     ES: 'Aplicar redimensionado'; PT: 'Aplicar redimensionamento'; AF: 'Pas grootte aan'),
    (EN: 'Cancel changes'; PL: 'Anuluj zmiany'; CS: 'Zrušit změny';
     FR: 'Annuler les modifications'; DE: 'Änderungen verwerfen'; IT: 'Annulla modifiche';
     ES: 'Cancelar cambios'; PT: 'Cancelar alterações'; AF: 'Kanselleer veranderinge'),
    (EN: 'X (px):'; PL: 'X (px):'; CS: 'X (px):';
     FR: 'X (px) :'; DE: 'X (px):'; IT: 'X (px):';
     ES: 'X (px):'; PT: 'X (px):'; AF: 'X (px):'),
    (EN: 'Y (px):'; PL: 'Y (px):'; CS: 'Y (px):';
     FR: 'Y (px) :'; DE: 'Y (px):'; IT: 'Y (px):';
     ES: 'Y (px):'; PT: 'Y (px):'; AF: 'Y (px):'),
    (EN: 'Apply crop'; PL: 'Zastosuj przycięcie'; CS: 'Použít oříznutí';
     FR: 'Appliquer le recadrage'; DE: 'Zuschnitt übernehmen'; IT: 'Applica ritaglio';
     ES: 'Aplicar recorte'; PT: 'Aplicar recorte'; AF: 'Pas knip toe'),
    (EN: 'Cancel crop'; PL: 'Anuluj przycięcie'; CS: 'Zrušit oříznutí';
     FR: 'Annuler le recadrage'; DE: 'Zuschnitt abbrechen'; IT: 'Annulla ritaglio';
     ES: 'Cancelar recorte'; PT: 'Cancelar recorte'; AF: 'Kanselleer knip'),
    (EN: 'Select colour'; PL: 'Wybierz kolor'; CS: 'Vybrat barvu';
     FR: 'Choisir une couleur'; DE: 'Farbe wählen'; IT: 'Seleziona colore';
     ES: 'Seleccionar color'; PT: 'Selecionar cor'; AF: 'Kies kleur'),
    (EN: 'Text colour'; PL: 'Kolor tekstu'; CS: 'Barva textu';
     FR: 'Couleur du texte'; DE: 'Textfarbe'; IT: 'Colore del testo';
     ES: 'Color del texto'; PT: 'Cor do texto'; AF: 'Tekskleur'),
    (EN: 'Font...'; PL: 'Wybierz czcionkę...'; CS: 'Písmo...';
     FR: 'Police…'; DE: 'Schriftart...'; IT: 'Carattere...';
     ES: 'Fuente...'; PT: 'Tipo de letra...'; AF: 'Lettertipe...'),
    (EN: 'Direction'; PL: 'Kierunek'; CS: 'Směr';
     FR: 'Direction'; DE: 'Richtung'; IT: 'Direzione';
     ES: 'Dirección'; PT: 'Direção'; AF: 'Rigting'),
    (EN: 'Increase'; PL: 'Zwiększ'; CS: 'Zvýšit';
     FR: 'Augmenter'; DE: 'Erhöhen'; IT: 'Aumenta';
     ES: 'Aumentar'; PT: 'Aumentar'; AF: 'Vergroot'),
    (EN: 'Decrease'; PL: 'Zmniejsz'; CS: 'Snížit';
     FR: 'Diminuer'; DE: 'Verringern'; IT: 'Diminuisci';
     ES: 'Disminuir'; PT: 'Diminuir'; AF: 'Verklein'),
    (EN: 'Dithering'; PL: 'Roztrząsanie'; CS: 'Dithering';
     FR: 'Tramage'; DE: 'Dithering'; IT: 'Retinatura';
     ES: 'Difuminado'; PT: 'Reticulação'; AF: 'Dither'),
    (EN: 'With dither (better quality)'; PL: 'Z roztrząsaniem (lepsza jakość)'; CS: 'S ditheringem (lepší kvalita)';
     FR: 'Avec tramage (meilleure qualité)'; DE: 'Mit Dither (bessere Qualität)'; IT: 'Con retinatura (qualità migliore)';
     ES: 'Con difuminado (mejor calidad)'; PT: 'Com reticulação (melhor qualidade)'; AF: 'Met dither (beste gehalte)'),
    (EN: 'With dither'; PL: 'Z roztrząsaniem'; CS: 'S ditheringem';
     FR: 'Avec tramage'; DE: 'Mit Dither'; IT: 'Con retinatura';
     ES: 'Con difuminado'; PT: 'Com reticulação'; AF: 'Met dither'),
    (EN: 'Without dither'; PL: 'Bez roztrząsania'; CS: 'Bez ditheringu';
     FR: 'Sans tramage'; DE: 'Ohne Dither'; IT: 'Senza retinatura';
     ES: 'Sin difuminado'; PT: 'Sem reticulação'; AF: 'Sonder dither'),
    (EN: 'Enabled'; PL: 'Włączone'; CS: 'Povoleno';
     FR: 'Activé'; DE: 'Aktiviert'; IT: 'Abilitato';
     ES: 'Activado'; PT: 'Ativado'; AF: 'Aangeskakel'),
    (EN: 'Disabled'; PL: 'Wyłączone'; CS: 'Zakázáno';
     FR: 'Désactivé'; DE: 'Deaktiviert'; IT: 'Disabilitato';
     ES: 'Desactivado'; PT: 'Desativado'; AF: 'Afgeskakel'),
    (EN: 'Intensity (1-10):'; PL: 'Intensywność (1–10):'; CS: 'Intenzita (1-10):';
     FR: 'Intensité (1-10) :'; DE: 'Intensität (1-10):'; IT: 'Intensità (1-10):';
     ES: 'Intensidad (1-10):'; PT: 'Intensidade (1-10):'; AF: 'Intensiteit (1-10):'),
    (EN: 'Brightness (0-200, default 100):'; PL: 'Jasność (0–200, domyślnie 100):'; CS: 'Jas (0-200, výchozí 100):';
     FR: 'Luminosité (0-200, valeur par défaut 100) :'; DE: 'Helligkeit (0-200, Standard 100):'; IT: 'Luminosità (0-200, predefinito 100):';
     ES: 'Brillo (0-200, predeterminado 100):'; PT: 'Luminosidade (0-200, predefinido 100):'; AF: 'Helderheid (0-200, standaard 100):'),
    (EN: 'Gamma (100 = no change):'; PL: 'Gamma (100 = brak zmian):'; CS: 'Gama (100 = beze změny):';
     FR: 'Gamma (100 = aucun changement) :'; DE: 'Gamma (100 = keine Änderung):'; IT: 'Gamma (100 = nessuna modifica):';
     ES: 'Gamma (100 = sin cambios):'; PT: 'Gama (100 = sem alteração):'; AF: 'Gamma (100 = geen verandering):'),
    (EN: 'Red (100 = no change):'; PL: 'Czerwony (100 = brak zmian):'; CS: 'Červená (100 = beze změny):';
     FR: 'Rouge (100 = aucun changement) :'; DE: 'Rot (100 = keine Änderung):'; IT: 'Rosso (100 = nessuna modifica):';
     ES: 'Rojo (100 = sin cambios):'; PT: 'Vermelho (100 = sem alteração):'; AF: 'Rooi (100 = geen verandering):'),
    (EN: 'Green (100 = no change):'; PL: 'Zielony (100 = brak zmian):'; CS: 'Zelená (100 = beze změny):';
     FR: 'Vert (100 = aucun changement) :'; DE: 'Grün (100 = keine Änderung):'; IT: 'Verde (100 = nessuna modifica):';
     ES: 'Verde (100 = sin cambios):'; PT: 'Verde (100 = sem alteração):'; AF: 'Groen (100 = geen verandering):'),
    (EN: 'Blue (100 = no change):'; PL: 'Niebieski (100 = brak zmian):'; CS: 'Modrá (100 = beze změny):';
     FR: 'Bleu (100 = aucun changement) :'; DE: 'Blau (100 = keine Änderung):'; IT: 'Blu (100 = nessuna modifica):';
     ES: 'Azul (100 = sin cambios):'; PT: 'Azul (100 = sem alteração):'; AF: 'Blou (100 = geen verandering):'),
    (EN: 'Intensity (1-100):'; PL: 'Intensywność (1–100):'; CS: 'Intenzita (1-100):';
     FR: 'Intensité (1-100) :'; DE: 'Intensität (1-100):'; IT: 'Intensità (1-100):';
     ES: 'Intensidad (1-100):'; PT: 'Intensidade (1-100):'; AF: 'Intensiteit (1-100):'),
    (EN: 'Intensity (0-100):'; PL: 'Intensywność (0–100):'; CS: 'Intenzita (0-100):';
     FR: 'Intensité (0-100) :'; DE: 'Intensität (0-100):'; IT: 'Intensità (0-100):';
     ES: 'Intensidad (0-100):'; PT: 'Intensidade (0-100):'; AF: 'Intensiteit (0-100):'),
    (EN: 'Radius (1-5):'; PL: 'Promień (1–5)'; CS: 'Poloměr (1-5):';
     FR: 'Rayon (1-5) :'; DE: 'Radius (1-5):'; IT: 'Raggio (1-5):';
     ES: 'Radio (1-5):'; PT: 'Raio (1-5):'; AF: 'Radius (1-5):'),
    (EN: 'Intensity (1-50):'; PL: 'Intensywność (1–50):'; CS: 'Intenzita (1-50):';
     FR: 'Intensité (1-50) :'; DE: 'Intensität (1-50):'; IT: 'Intensità (1-50):';
     ES: 'Intensidad (1-50):'; PT: 'Intensidade (1-50):'; AF: 'Intensiteit (1-50):'),
    (EN: 'Cell size (1-100):'; PL: 'Rozmiar komórki (1–100):'; CS: 'Velikost buňky (1-100):';
     FR: 'Taille de cellule (1-100) :'; DE: 'Zellgröße (1-100):'; IT: 'Dimensione cella (1-100):';
     ES: 'Tamaño de celda (1-100):'; PT: 'Tamanho da célula (1-100):'; AF: 'Selgrootte (1-100):'),
    (EN: 'Angle (0-179°):'; PL: 'Kąt linii (0–179°):'; CS: 'Úhel (0-179°):';
     FR: 'Angle (0-179°) :'; DE: 'Winkel (0-179°):'; IT: 'Angolo (0-179°):';
     ES: 'Ángulo (0-179°):'; PT: 'Ângulo (0-179°):'; AF: 'Hoek (0-179°):'),
    (EN: 'Cell size (px):'; PL: 'Rozmiar komórki (px):'; CS: 'Velikost buňky (px):';
     FR: 'Taille de cellule (px) :'; DE: 'Zellgröße (px):'; IT: 'Dimensione cella (px):';
     ES: 'Tamaño de celda (px):'; PT: 'Tamanho da célula (px):'; AF: 'Selgrootte (px):'),
    (EN: 'Max line thickness (1-8):'; PL: 'Maksymalna grubość linii (1–8):'; CS: 'Max. tloušťka čáry (1-8):';
     FR: 'Épaisseur maximale de ligne (1-8) :'; DE: 'Max. Linienstärke (1-8):'; IT: 'Spessore massimo della linea (1-8):';
     ES: 'Grosor máximo de línea (1-8):'; PT: 'Espessura máxima da linha (1-8):'; AF: 'Maksimum lyndikte (1-8):'),
    (EN: 'Cell size (4-64 px):'; PL: 'Rozmiar komórki (4–64 px):'; CS: 'Velikost buňky (4-64 px):';
     FR: 'Taille de cellule (4-64 px) :'; DE: 'Zellgröße (4-64 px):'; IT: 'Dimensione cella (4-64 px):';
     ES: 'Tamaño de celda (4-64 px):'; PT: 'Tamanho da célula (4-64 px):'; AF: 'Selgrootte (4-64 px):'),
    (EN: 'Subcell dot size (3-8 px):'; PL: 'Rozmiar podkomórki kropki (3–8 px):'; CS: 'Velikost bodu v buňce (3-8 px):';
     FR: 'Taille des sous-points (3-8 px) :'; DE: 'Punktgröße (3-8 px):'; IT: 'Dimensione del punto della sottocella (3-8 px):';
     ES: 'Tamaño de punto de subcelda (3-8 px):'; PT: 'Tamanho do ponto da subcélula (3-8 px):'; AF: 'Subsel-puntgrootte (3-8 px):'),
    (EN: 'Threshold (1-100):'; PL: 'Próg (1–100):'; CS: 'Práh (1-100):';
     FR: 'Seuil (1-100) :'; DE: 'Schwellwert (1-100):'; IT: 'Soglia (1-100):';
     ES: 'Umbral (1-100):'; PT: 'Limiar (1-100):'; AF: 'Drempel (1-100):'),
    (EN: 'Ink amount (lighter = less):'; PL: 'Ilość tuszu (jaśniejsze = mniej):'; CS: 'Množství inkoustu (světlejší = méně):';
     FR: 'Quantité d’encre (plus clair = moins) :'; DE: 'Tintenmenge (heller = weniger):'; IT: 'Quantità di inchiostro (più chiaro = meno):';
     ES: 'Cantidad de tinta (más claro = menos):'; PT: 'Quantidade de tinta (mais claro = menos):'; AF: 'Inkhoeveelheid (ligter = minder):'),
    (EN: 'Strength (0-100):'; PL: 'Siła efektu (0–100):'; CS: 'Síla (0-100):';
     FR: 'Force (0-100) :'; DE: 'Stärke (0-100):'; IT: 'Intensità (0-100):';
     ES: 'Intensidad (0-100):'; PT: 'Intensidade (0-100):'; AF: 'Intensiteit (0-100):'),
    (EN: 'Saturation (0-100):'; PL: 'Nasycenie (0–100):'; CS: 'Sytost (0-100):';
     FR: 'Saturation (0-100) :'; DE: 'Sättigung (0-100):'; IT: 'Saturazione (0-100):';
     ES: 'Saturación (0-100):'; PT: 'Saturação (0-100):'; AF: 'Versadiging (0-100):'),
    (EN: 'Contrast (0-100):'; PL: 'Kontrast (0–100):'; CS: 'Kontrast (0-100):';
     FR: 'Contraste (0-100) :'; DE: 'Kontrast (0-100):'; IT: 'Contrasto (0-100):';
     ES: 'Contraste (0-100):'; PT: 'Contraste (0-100):'; AF: 'Kontras (0-100):'),
    (EN: 'Curve (1-5):'; PL: 'Krzywa (1–5):'; CS: 'Křivka (1-5):';
     FR: 'Courbe (1-5) :'; DE: 'Kurve (1-5):'; IT: 'Curva (1-5):';
     ES: 'Curva (1-5):'; PT: 'Curva (1-5):'; AF: 'Kurwe (1-5):'),
    (EN: 'Smart Curves (0-100):'; PL: 'Sprytne krzywe (0–100):'; CS: 'Chytré křivky (0-100):';
     FR: 'Courbes intelligentes (0-100) :'; DE: 'Intelligente Kurven (0-100):'; IT: 'Curve intelligenti (0-100):';
     ES: 'Curvas inteligentes (0-100):'; PT: 'Curvas inteligentes (0-100):'; AF: 'Slim kurwes (0-100):'),
    (EN: 'Black point (0-255):'; PL: 'Czarny punkt (0–255):'; CS: 'Černý bod (0-255):';
     FR: 'Point noir (0-255) :'; DE: 'Schwarzpunkt (0-255):'; IT: 'Punto di nero (0-255):';
     ES: 'Punto negro (0-255):'; PT: 'Ponto de preto (0-255):'; AF: 'Swartpunt (0-255):'),
    (EN: 'White point (0-255):'; PL: 'Biały punkt (0–255):'; CS: 'Bílý bod (0-255):';
     FR: 'Point blanc (0-255) :'; DE: 'Weißpunkt (0-255):'; IT: 'Punto di bianco (0-255):';
     ES: 'Punto blanco (0-255):'; PT: 'Ponto de branco (0-255):'; AF: 'Witpunt (0-255):'),
    (EN: 'Straighten angle (-10 to +10°):'; PL: 'Kąt prostowania (-10 do +10 stopni):'; CS: 'Úhel narovnání (-10 až +10°):';
     FR: 'Angle de redressement (-10 à +10°) :'; DE: 'Begradigungswinkel (-10 bis +10°):'; IT: 'Angolo di raddrizzamento (-10 a +10°):';
     ES: 'Ángulo de enderezado (-10 a +10°):'; PT: 'Ângulo de endireitamento (-10 a +10°):'; AF: 'Reguitmaakhoek (-10 tot +10°):'),
    (EN: 'Apply straighten and close'; PL: 'Zastosuj prostowanie i zamknij'; CS: 'Použít narovnání a zavřít';
     FR: 'Appliquer le redressement et fermer'; DE: 'Begradigung übernehmen und schließen'; IT: 'Applica raddrizzamento e chiudi';
     ES: 'Aplicar enderezado y cerrar'; PT: 'Aplicar endireitamento e fechar'; AF: 'Pas reguitmaak toe en sluit'),
    (EN: 'Apply layer changes and close'; PL: 'Zastosuj zmiany warstw i zamknij'; CS: 'Použít změny vrstev a zavřít';
     FR: 'Appliquer les modifications du calque et fermer'; DE: 'Ebenen-Änderungen übernehmen und schließen'; IT: 'Applica modifiche del livello e chiudi';
     ES: 'Aplicar cambios de la capa y cerrar'; PT: 'Aplicar alterações da camada e fechar'; AF: 'Pas laagveranderinge toe en sluit'),
    (EN: 'Close without saving'; PL: 'Zamknij bez zapisywania'; CS: 'Zavřít bez uložení';
     FR: 'Fermer sans enregistrer'; DE: 'Ohne Speichern schließen'; IT: 'Chiudi senza salvare';
     ES: 'Cerrar sin guardar'; PT: 'Fechar sem guardar'; AF: 'Sluit sonder om te stoor'),
    (EN: 'Shadow colour'; PL: 'Kolor cieni'; CS: 'Barva stínů';
     FR: 'Couleur de l’ombre'; DE: 'Schattenfarbe'; IT: 'Colore delle ombre';
     ES: 'Color de las sombras'; PT: 'Cor da sombra'; AF: 'Skadukleur'),
    (EN: 'Highlight colour'; PL: 'Kolor świateł'; CS: 'Barva světel';
     FR: 'Couleur des hautes lumières'; DE: 'Lichtfarbe'; IT: 'Colore delle luci';
     ES: 'Color de las luces'; PT: 'Cor da luz'; AF: 'Hoogtepuntkleur'),
    (EN: 'Ink colour'; PL: 'Kolor tuszu'; CS: 'Barva inkoustu';
     FR: 'Couleur de l’encre'; DE: 'Tintenfarbe'; IT: 'Colore dell''inchiostro';
     ES: 'Color de la tinta'; PT: 'Cor da tinta'; AF: 'Inkkleur'),
    (EN: 'Paper colour'; PL: 'Kolor papieru'; CS: 'Barva papíru';
     FR: 'Couleur du papier'; DE: 'Papierfarbe'; IT: 'Colore della carta';
     ES: 'Color del papel'; PT: 'Cor do papel'; AF: 'Papierkleur'),
    (EN: 'Preset name:'; PL: 'Nazwa ustawienia:'; CS: 'Název předvolby:';
     FR: 'Nom du préréglage :'; DE: 'Voreinstellungsname:'; IT: 'Nome del predefinito:';
     ES: 'Nombre del preajuste:'; PT: 'Nome da predefinição:'; AF: 'Voorinstellingsnaam:'),
    (EN: 'Load'; PL: 'Wczytaj'; CS: 'Načíst';
     FR: 'Charger'; DE: 'Laden'; IT: 'Carica';
     ES: 'Cargar'; PT: 'Carregar'; AF: 'Laai'),
    (EN: 'Delete'; PL: 'Usuń'; CS: 'Smazat';
     FR: 'Supprimer'; DE: 'Löschen'; IT: 'Elimina';
     ES: 'Eliminar'; PT: 'Eliminar'; AF: 'Vee uit'),
    (EN: 'Setting'; PL: 'Ustawienie'; CS: 'Nastavení';
     FR: 'Réglage'; DE: 'Einstellung'; IT: 'Impostazione';
     ES: 'Ajuste'; PT: 'Definição'; AF: 'Instelling'),
    (EN: 'Brightness'; PL: 'Jasność'; CS: 'Jas';
     FR: 'Luminosité'; DE: 'Helligkeit'; IT: 'Luminosità';
     ES: 'Brillo'; PT: 'Luminosidade'; AF: 'Helderheid'),
    (EN: 'Sharpen'; PL: 'Wyostrzenie'; CS: 'Doostřit';
     FR: 'Netteté'; DE: 'Schärfen'; IT: 'Nitidezza';
     ES: 'Enfocar'; PT: 'Nitidez'; AF: 'Verskerp'),
    (EN: 'Solarise'; PL: 'Solaryzacja'; CS: 'Solarizace';
     FR: 'Solariser'; DE: 'Solarisieren'; IT: 'Solarizza';
     ES: 'Solarizar'; PT: 'Solarizar'; AF: 'Solariseer'),
    (EN: 'Sepia'; PL: 'Sepia'; CS: 'Sépie';
     FR: 'Sépia'; DE: 'Sepia'; IT: 'Seppia';
     ES: 'Sepia'; PT: 'Sépia'; AF: 'Sepia'),
    (EN: 'Oil paint'; PL: 'Obraz olejny'; CS: 'Olejomalba';
     FR: 'Peinture à l’huile'; DE: 'Ölgemälde'; IT: 'Pittura a olio';
     ES: 'Pintura al óleo'; PT: 'Pintura a óleo'; AF: 'Olieverf'),
    (EN: 'Charcoal'; PL: 'Węgiel'; CS: 'Uhel';
     FR: 'Fusain'; DE: 'Kohlezeichnung'; IT: 'Carboncino';
     ES: 'Carboncillo'; PT: 'Carvão'; AF: 'Houtskool'),
    (EN: 'Blur'; PL: 'Rozmycie'; CS: 'Rozmazání';
     FR: 'Flou'; DE: 'Weichzeichner'; IT: 'Sfocatura';
     ES: 'Desenfoque'; PT: 'Desfocar'; AF: 'Vervaag'),
    (EN: 'Pixelate'; PL: 'Pikselizacja'; CS: 'Pixelace';
     FR: 'Pixeliser'; DE: 'Pixelieren'; IT: 'Pixelizza';
     ES: 'Pixelar'; PT: 'Pixelizar'; AF: 'Pikseleer'),
    (EN: 'Vignette'; PL: 'Winietowanie'; CS: 'Vinětace';
     FR: 'Vignette'; DE: 'Vignette'; IT: 'Vignettatura';
     ES: 'Viñeta'; PT: 'Vinheta'; AF: 'Vignet'),
    (EN: 'Edge detection'; PL: 'Detekcja krawędzi'; CS: 'Detekce hran';
     FR: 'Détection des contours'; DE: 'Kantenerkennung'; IT: 'Rilevamento bordi';
     ES: 'Detección de bordes'; PT: 'Deteção de contornos'; AF: 'Randopsporing'),
    (EN: 'Film grain'; PL: 'Ziarno filmowe'; CS: 'Zrno filmu';
     FR: 'Grain argentique'; DE: 'Filmkorn'; IT: 'Grana della pellicola';
     ES: 'Grano de película'; PT: 'Grão de película'; AF: 'Filmkorrel'),
    (EN: 'Save Duotone preset'; PL: 'Zapisz ustawienie'; CS: 'Uložit předvolbu duotónu';
     FR: 'Enregistrer le préréglage Duotone'; DE: 'Duoton-Voreinstellung speichern'; IT: 'Salva predefinito Duotono';
     ES: 'Guardar preajuste de Duotono'; PT: 'Guardar predefinição Duotom'; AF: 'Stoor duotoon-voorinstelling'),
    (EN: 'Load Duotone preset'; PL: 'Wczytaj ustawienie'; CS: 'Načíst předvolbu duotónu';
     FR: 'Charger le préréglage Duotone'; DE: 'Duoton-Voreinstellung laden'; IT: 'Carica predefinito Duotono';
     ES: 'Cargar preajuste de Duotono'; PT: 'Carregar predefinição Duotom'; AF: 'Laai duotoon-voorinstelling'),
    (EN: 'Contrast'; PL: 'Kontrast'; CS: 'Kontrast';
     FR: 'Contraste'; DE: 'Kontrast'; IT: 'Contrasto';
     ES: 'Contraste'; PT: 'Contraste'; AF: 'Kontras'),
    (EN: 'Crop'; PL: 'Kadrowanie'; CS: 'Oříznutí';
     FR: 'Recadrer'; DE: 'Zuschneiden'; IT: 'Ritaglia';
     ES: 'Recortar'; PT: 'Recortar'; AF: 'Sny uit'),
    (EN: 'Resize'; PL: 'Zmiana rozmiaru'; CS: 'Změna velikosti';
     FR: 'Redimensionner'; DE: 'Größe ändern'; IT: 'Ridimensiona';
     ES: 'Redimensionar'; PT: 'Redimensionar'; AF: 'Verander grootte'),
    (EN: 'White balance'; PL: 'Balans bieli'; CS: 'Vyvážení bílé';
     FR: 'Balance des blancs'; DE: 'Weißabgleich'; IT: 'Bilanciamento del bianco';
     ES: 'Balance de blancos'; PT: 'Balanço de brancos'; AF: 'Witbalans'),
    (EN: 'Levels'; PL: 'Poziomy'; CS: 'Úrovně';
     FR: 'Niveaux'; DE: 'Tonwertkorrektur'; IT: 'Livelli';
     ES: 'Niveles'; PT: 'Níveis'; AF: 'Vlakke'),
    (EN: 'Vivid'; PL: 'Soczystość'; CS: 'Živé barvy';
     FR: 'Éclat'; DE: 'Brillant'; IT: 'Vividezza';
     ES: 'Intensificar'; PT: 'Vividez'; AF: 'Lewendigheid'),
    (EN: 'Photo enhancement'; PL: 'Wzmocnienie zdjęcia'; CS: 'Vylepšení fotografie';
     FR: 'Amélioration photo'; DE: 'Fotoverstärkung'; IT: 'Miglioramento fotografico';
     ES: 'Mejora fotográfica'; PT: 'Melhoria fotográfica'; AF: 'Fotoverbetering'),
    (EN: 'Layers'; PL: 'Warstwy'; CS: 'Vrstvy';
     FR: 'Calques'; DE: 'Ebenen'; IT: 'Livelli';
     ES: 'Capas'; PT: 'Camadas'; AF: 'Lae'),
    (EN: 'Straighten scan'; PL: 'Prostowanie skanu'; CS: 'Narovnat sken';
     FR: 'Redresser le scan'; DE: 'Scan begradigen'; IT: 'Raddrizza scansione';
     ES: 'Enderezar escaneo'; PT: 'Endireitar digitalização'; AF: 'Reguit maak'),
    (EN: 'Colourise'; PL: 'Kolorowanie'; CS: 'Kolorovat';
     FR: 'Coloriser'; DE: 'Einfärben'; IT: 'Colorizza';
     ES: 'Colorear'; PT: 'Colorir'; AF: 'Kleur in'),
    (EN: 'HSB balance'; PL: 'Balans HSB'; CS: 'HSB vyvážení';
     FR: 'Équilibre HSB'; DE: 'HSB-Gleichgewicht'; IT: 'Bilanciamento HSB';
     ES: 'Balance HSB'; PT: 'Balanço HSB'; AF: 'HSB-balans'),
    (EN: 'Black & white'; PL: 'Czarno-biały'; CS: 'Černobíle';
     FR: 'Noir et blanc'; DE: 'Schwarz & Weiß'; IT: 'Bianco e nero';
     ES: 'Blanco y negro'; PT: 'Preto e branco'; AF: 'Swart en wit'),
    (EN: 'Posterise'; PL: 'Posteryzacja'; CS: 'Posterizace';
     FR: 'Postériser'; DE: 'Posterisieren'; IT: 'Posterizza';
     ES: 'Posterizar'; PT: 'Posterizar'; AF: 'Posteriseer'),
    (EN: 'Engraving'; PL: 'Grawerowanie'; CS: 'Rytina';
     FR: 'Gravure'; DE: 'Gravur'; IT: 'Incisione';
     ES: 'Grabado'; PT: 'Gravura'; AF: 'Gravering'),
    (EN: 'Crosshatch'; PL: 'Krzyżowanie'; CS: 'Křížové šrafování';
     FR: 'Hachures'; DE: 'Schraffur'; IT: 'Tratteggio incrociato';
     ES: 'Tramado cruzado'; PT: 'Hachura cruzada'; AF: 'Kruisarsering'),
    (EN: 'Halftone'; PL: 'Rosnące kropki'; CS: 'Půltón';
     FR: 'Tramage'; DE: 'Wachsende Punkte'; IT: 'Mezzitoni';
     ES: 'Semitonos'; PT: 'Meios-tons'; AF: 'Halftoon'),
    (EN: 'Stipple'; PL: 'Kropkowanie'; CS: 'Tečkování';
     FR: 'Pointillisme'; DE: 'Punktierung'; IT: 'Puntinatura';
     ES: 'Punteado'; PT: 'Pontilhado'; AF: 'Stippeling'),
    (EN: 'Dice'; PL: 'Kostkowanie'; CS: 'Kostky';
     FR: 'Dés'; DE: 'Würfel'; IT: 'Dadi';
     ES: 'Dados'; PT: 'Dados'; AF: 'Dobbelstene'),
    (EN: 'Linocut'; PL: 'Linoryt'; CS: 'Linoryt';
     FR: 'Linogravure'; DE: 'Linolschnitt'; IT: 'Linoleografia';
     ES: 'Linograbado'; PT: 'Linogravura'; AF: 'Linosnee'),
    (EN: 'Risograph'; PL: 'Risografia'; CS: 'Risograf';
     FR: 'Risographie'; DE: 'Risografie'; IT: 'Risografia';
     ES: 'Risografía'; PT: 'Risografia'; AF: 'Risografie'),
    (EN: 'Screen print'; PL: 'Sitodruk'; CS: 'Sítotisk';
     FR: 'Sérigraphie'; DE: 'Siebdruck'; IT: 'Serigrafia';
     ES: 'Serigrafía'; PT: 'Serigrafia'; AF: 'Sifdruk'),
    (EN: 'OCS 32-colour palette'; PL: 'Paleta OCS 32 kolory'; CS: 'OCS 32barevná paleta';
     FR: 'Palette OCS 32 couleurs'; DE: 'OCS 32-Farben-Palette'; IT: 'Tavolozza OCS a 32 colori';
     ES: 'Paleta OCS de 32 colores'; PT: 'Paleta OCS de 32 cores'; AF: 'OCS 32-kleurpalet'),
    (EN: 'EHB 64-colour palette'; PL: 'Paleta EHB 64 kolory'; CS: 'EHB 64barevná paleta';
     FR: 'Palette EHB 64 couleurs'; DE: 'EHB 64-Farben-Palette'; IT: 'Tavolozza EHB a 64 colori';
     ES: 'Paleta EHB de 64 colores'; PT: 'Paleta EHB de 64 cores'; AF: 'EHB 64-kleurpalet'),
    (EN: 'AGA 256-colour palette'; PL: 'Paleta AGA 256 kolorów'; CS: 'AGA 256barevná paleta';
     FR: 'Palette AGA 256 couleurs'; DE: 'AGA 256-Farben-Palette'; IT: 'Tavolozza AGA a 256 colori';
     ES: 'Paleta AGA de 256 colores'; PT: 'Paleta AGA de 256 cores'; AF: 'AGA 256-kleurpalet'),
    (EN: 'Workbench 256-colour palette'; PL: 'Paleta Workbench 256 kolorów'; CS: 'Workbench 256barevná paleta';
     FR: 'Palette Workbench 256 couleurs'; DE: 'Workbench 256-Farben-Palette'; IT: 'Tavolozza Workbench a 256 colori';
     ES: 'Paleta Workbench de 256 colores'; PT: 'Paleta Workbench de 256 cores'; AF: 'Workbench 256-kleurpalet'),
    (EN: 'MagicWB 8-colour palette'; PL: 'Paleta MagicWB 8 kolorów'; CS: 'MagicWB 8barevná paleta';
     FR: 'Palette MagicWB 8 couleurs'; DE: 'MagicWB 8-Farben-Palette'; IT: 'Tavolozza MagicWB a 8 colori';
     ES: 'Paleta MagicWB de 8 colores'; PT: 'Paleta MagicWB de 8 cores'; AF: 'MagicWB 8-kleurpalet'),
    (EN: 'Barrel distortion'; PL: 'Dystorsja'; CS: 'Soudkové zkreslení';
     FR: 'Distorsion en barillet'; DE: 'Tonnenverzerrung'; IT: 'Distorsione a barilotto';
     ES: 'Distorsión de barril'; PT: 'Distorção de barril'; AF: 'Vatvervorming'),
    (EN: 'Arc distortion'; PL: 'Dystorsja łukowa'; CS: 'Obloukové zkreslení';
     FR: 'Distorsion en arc'; DE: 'Bogenverzerrung'; IT: 'Distorsione ad arco';
     ES: 'Distorsión de arco'; PT: 'Distorção em arco'; AF: 'Boogvervorming'),
    (EN: 'Swirl'; PL: 'Wir'; CS: 'Víření';
     FR: 'Tourbillon'; DE: 'Wirbel'; IT: 'Vortice';
     ES: 'Remolino'; PT: 'Redemoinho'; AF: 'Draaikolk'),
    (EN: 'Water ripple'; PL: 'Fale wodne'; CS: 'Vodní vlnění';
     FR: 'Ondulation'; DE: 'Wasserwelle'; IT: 'Increspatura dell''acqua';
     ES: 'Ondulación del agua'; PT: 'Ondulação da água'; AF: 'Waterrimpeling'),
    (EN: 'Polar distortion'; PL: 'Zniekształcenie biegunowe'; CS: 'Polární zkreslení';
     FR: 'Distorsion polaire'; DE: 'Polarverzerrung'; IT: 'Distorsione polare';
     ES: 'Distorsión polar'; PT: 'Distorção polar'; AF: 'Polêre vervorming'),
    (EN: 'Preferences'; PL: 'Jakość zapisu'; CS: 'Předvolby';
     FR: 'Préférences'; DE: 'Einstellungen'; IT: 'Preferenze';
     ES: 'Preferencias'; PT: 'Preferências'; AF: 'Voorkeure'),
    (EN: 'Saturation (0-200, default 100):'; PL: 'Nasycenie (0–200, domyślnie 100):'; CS: 'Sytost (0-200, výchozí 100):';
     FR: 'Saturation (0-200, valeur par défaut 100) :'; DE: 'Sättigung (0-200, Standard 100):'; IT: 'Saturazione (0-200, predefinito 100):';
     ES: 'Saturación (0-200, predeterminado 100):'; PT: 'Saturação (0-200, predefinido 100):'; AF: 'Versadiging (0-200, standaard 100):'),
    (EN: 'Hue (0-200, default 100):'; PL: 'Odcień (0–200, domyślnie 100):'; CS: 'Odstín (0-200, výchozí 100):';
     FR: 'Teinte (0-200, valeur par défaut 100) :'; DE: 'Farbton (0-200, Standard 100):'; IT: 'Tonalità (0-200, predefinito 100):';
     ES: 'Tono (0-200, predeterminado 100):'; PT: 'Tonalidade (0-200, predefinido 100):'; AF: 'Tint (0-200, standaard 100):'),
    (EN: 'Contrast (0-10):'; PL: 'Kontrast przed konwersją (0–10):'; CS: 'Kontrast (0-10):';
     FR: 'Contraste (0-10) :'; DE: 'Kontrast (0-10):'; IT: 'Contrasto (0-10):';
     ES: 'Contraste (0-10):'; PT: 'Contraste (0-10):'; AF: 'Kontras (0-10):'),
    (EN: 'Number of colours (2-64):'; PL: 'Liczba kolorów (2–64):'; CS: 'Počet barev (2-64):';
     FR: 'Nombre de couleurs (2-64) :'; DE: 'Farbanzahl (2-64):'; IT: 'Numero di colori (2-64):';
     ES: 'Número de colores (2-64):'; PT: 'Número de cores (2-64):'; AF: 'Aantal kleure (2-64):'),
    (EN: 'Opacity:'; PL: 'Krycie:'; CS: 'Krytí:';
     FR: 'Opacité :'; DE: 'Deckkraft:'; IT: 'Opacità:';
     ES: 'Opacidad:'; PT: 'Opacidade:'; AF: 'Ondeursigtigheid:'),
    (EN: 'Mode:'; PL: 'Tryb:'; CS: 'Režim:';
     FR: 'Mode :'; DE: 'Modus:'; IT: 'Modalità:';
     ES: 'Modo:'; PT: 'Modo:'; AF: 'Modus:'),
    (EN: 'Select colour...'; PL: 'Wybierz kolor...'; CS: 'Vybrat barvu...';
     FR: 'Choisir une couleur…'; DE: 'Farbe wählen...'; IT: 'Seleziona colore...';
     ES: 'Seleccionar color...'; PT: 'Selecionar cor...'; AF: 'Kies kleur...'),
    (EN: 'Select type:'; PL: 'Wybierz rodzaj:'; CS: 'Vyberte typ:';
     FR: 'Choisir le type :'; DE: 'Typ wählen:'; IT: 'Seleziona tipo:';
     ES: 'Seleccionar tipo:'; PT: 'Selecionar tipo:'; AF: 'Kies tipe:'),
    (EN: 'Select arc angle:'; PL: 'Wybierz kąt łuku:'; CS: 'Vyberte úhel oblouku:';
     FR: 'Choisir l’angle de l’arc :'; DE: 'Bogenwinkel auswählen:'; IT: 'Seleziona l''angolo dell''arco:';
     ES: 'Seleccionar ángulo del arco:'; PT: 'Selecionar ângulo do arco:'; AF: 'Kies booghoek:'),
    (EN: 'Select intensity:'; PL: 'Wybierz intensywność:'; CS: 'Vyberte intenzitu:';
     FR: 'Choisir l’intensité :'; DE: 'Intensität auswählen:'; IT: 'Seleziona intensità:';
     ES: 'Seleccionar intensidad:'; PT: 'Selecionar intensidade:'; AF: 'Kies intensiteit:'),
    (EN: 'Select variant:'; PL: 'Wybierz wariant:'; CS: 'Vyberte variantu:';
     FR: 'Choisir la variante :'; DE: 'Variante auswählen:'; IT: 'Seleziona variante:';
     ES: 'Seleccionar variante:'; PT: 'Selecionar variante:'; AF: 'Kies variant:'),
    (EN: 'Error'; PL: 'Błąd'; CS: 'Chyba';
     FR: 'Erreur'; DE: 'Fehler'; IT: 'Errore';
     ES: 'Error'; PT: 'Erro'; AF: 'Fout'),
    (EN: 'Unsupported file format.'; PL: 'Nieobsługiwany format pliku'; CS: 'Nepodporovaný formát souboru.';
     FR: 'Format de fichier non pris en charge.'; DE: 'Nicht unterstütztes Dateiformat.'; IT: 'Formato file non supportato.';
     ES: 'Formato de archivo no compatible.'; PT: 'Formato de ficheiro não suportado.'; AF: 'Lêerformaat word nie ondersteun nie.'),
    (EN: 'Snapshot'; PL: 'Migawka'; CS: 'Snímek';
     FR: 'Instantané'; DE: 'Schnappschuss'; IT: 'Istantanea';
     ES: 'Instantánea'; PT: 'Instantâneo'; AF: 'Kiekie'),
    (EN: 'Original'; PL: 'Oryginał'; CS: 'Originál';
     FR: 'Original'; DE: 'Original'; IT: 'Originale';
     ES: 'Original'; PT: 'Original'; AF: 'Oorspronklik'),
    (EN: 'Gamma (10-500, 100=1.0):'; PL: 'Gamma (10–500, 100=1.0):'; CS: 'Gama (10-500, 100=1,0):';
     FR: 'Gamma (10-500, 100 = 1,0) :'; DE: 'Gamma (10–500, 100=1,0):'; IT: 'Gamma (10-500, 100 = 1,0):';
     ES: 'Gamma (10-500, 100 = 1,0):'; PT: 'Gama (10-500, 100 = 1,0):'; AF: 'Gamma (10-500, 100 = 1,0):'),
    (EN: 'Add layer'; PL: 'Efekt A'; CS: 'Přidat vrstvu';
     FR: 'Ajouter un calque'; DE: 'Ebene hinzufügen'; IT: 'Aggiungi livello';
     ES: 'Añadir capa'; PT: 'Adicionar camada'; AF: 'Voeg laag by'),
    (EN: 'Merge layers'; PL: 'Efekt B'; CS: 'Sloučit vrstvy';
     FR: 'Fusionner les calques'; DE: 'Ebenen zusammenführen'; IT: 'Unisci livelli';
     ES: 'Combinar capas'; PT: 'Unir camadas'; AF: 'Voeg lae saam'),
    (EN: 'Histogram equalisation'; PL: 'Wyrównanie histogramu'; CS: 'Vyrovnání histogramu';
     FR: 'Égalisation de l’histogramme'; DE: 'Histogramm-Entzerrung'; IT: 'Equalizzazione dell''istogramma';
     ES: 'Ecualización del histograma'; PT: 'Equalização do histograma'; AF: 'Histogram-egalisering'),
    (EN: 'Undo:'; PL: 'Cofnij'; CS: 'Zpět:';
     FR: 'Annuler :'; DE: 'Rückgängig:'; IT: 'Annulla:';
     ES: 'Deshacer:'; PT: 'Anular:'; AF: 'Ontdoen:'),
    (EN: 'Redo:'; PL: 'Ponów'; CS: 'Znovu:';
     FR: 'Rétablir :'; DE: 'Wiederholen:'; IT: 'Ripristina:';
     ES: 'Rehacer:'; PT: 'Refazer:'; AF: 'Herdoen:'),
    (EN: 'HDR 2'; PL: 'Wzmocnienie zdjęcia'; CS: 'HDR 2';
     FR: 'HDR 2'; DE: 'HDR 2'; IT: 'HDR 2';
     ES: 'HDR 2'; PT: 'HDR 2'; AF: 'HDR 2'),
    (EN: 'WB 1.x'; PL: 'Workbench 1.x'; CS: 'WB 1.x';
     FR: 'WB 1.x'; DE: 'WB 1.x'; IT: 'WB 1.x';
     ES: 'WB 1.x'; PT: 'WB 1.x'; AF: 'WB 1.x'),
    (EN: 'WB 2.x'; PL: 'Workbench 2.x'; CS: 'WB 2.x';
     FR: 'WB 2.x'; DE: 'WB 2.x'; IT: 'WB 2.x';
     ES: 'WB 2.x'; PT: 'WB 2.x'; AF: 'WB 2.x'),
    (EN: 'OCS 32'; PL: 'OCS 32'; CS: 'OCS 32';
     FR: 'OCS 32'; DE: 'OCS 32'; IT: 'OCS 32';
     ES: 'OCS 32'; PT: 'OCS 32'; AF: 'OCS 32'),
    (EN: 'EHB'; PL: 'EHB'; CS: 'EHB';
     FR: 'EHB'; DE: 'EHB'; IT: 'EHB';
     ES: 'EHB'; PT: 'EHB'; AF: 'EHB'),
    (EN: 'AGA 256'; PL: 'AGA 256'; CS: 'AGA 256';
     FR: 'AGA 256'; DE: 'AGA 256'; IT: 'AGA 256';
     ES: 'AGA 256'; PT: 'AGA 256'; AF: 'AGA 256'),
    (EN: 'WB 256'; PL: 'WB 256'; CS: 'WB 256';
     FR: 'WB 256'; DE: 'WB 256'; IT: 'WB 256';
     ES: 'WB 256'; PT: 'WB 256'; AF: 'WB 256'),
    (EN: 'MagicWB'; PL: 'MagicWB'; CS: 'MagicWB';
     FR: 'MagicWB'; DE: 'MagicWB'; IT: 'MagicWB';
     ES: 'MagicWB'; PT: 'MagicWB'; AF: 'MagicWB'),
    (EN: 'Flip horizontal'; PL: 'Lustro poziome'; CS: 'Převrátit vodorovně';
     FR: 'Retourner horizontalement'; DE: 'Horizontal spiegeln'; IT: 'Rifletti orizzontalmente';
     ES: 'Voltear horizontalmente'; PT: 'Espelhar horizontalmente'; AF: 'Spieël horisontaal'),
    (EN: 'Flip vertical'; PL: 'Lustro pionowe'; CS: 'Převrátit svisle';
     FR: 'Retourner verticalement'; DE: 'Vertikal spiegeln'; IT: 'Rifletti verticalmente';
     ES: 'Voltear verticalmente'; PT: 'Espelhar verticalmente'; AF: 'Spieël vertikaal'),
    (EN: 'Rotate 180'; PL: 'Obrót 180°'; CS: 'Otočit 180°';
     FR: 'Pivoter de 180°'; DE: '180° drehen'; IT: 'Ruota di 180°';
     ES: 'Girar 180°'; PT: 'Rodar 180°'; AF: 'Draai 180°'),
    (EN: 'Straighten'; PL: 'Prostowanie'; CS: 'Narovnat';
     FR: 'Redresser'; DE: 'Geraderichten'; IT: 'Raddrizza';
     ES: 'Enderezar'; PT: 'Endireitar'; AF: 'Reguit maak'),
    (EN: 'False-colour IR'; PL: 'Podczerwień'; CS: 'Falešné barvy IR';
     FR: 'Infrarouge en fausses couleurs'; DE: 'Falschfarben-IR'; IT: 'Infrarosso a falsi colori';
     ES: 'Infrarrojo en falso color'; PT: 'Infravermelho em falsas cores'; AF: 'Valskleur-infrarooi'),
    (EN: 'Thermal'; PL: 'Termiczny'; CS: 'Termální';
     FR: 'Thermique'; DE: 'Thermisch'; IT: 'Termico';
     ES: 'Térmico'; PT: 'Térmico'; AF: 'Termies'),
    (EN: 'Emboss'; PL: 'Wytłaczanie'; CS: 'Reliéf';
     FR: 'Estampage'; DE: 'Prägen'; IT: 'Rilievo';
     ES: 'Relieve'; PT: 'Relevo'; AF: 'Reliëf'),
    (EN: 'Duotone'; PL: 'Dwukolor'; CS: 'Duotón';
     FR: 'Duotone'; DE: 'Duoton'; IT: 'Duotono';
     ES: 'Duotono'; PT: 'Duotom'; AF: 'Duotoon'),
    (EN: 'Contrast (before conversion)'; PL: 'Kontrast (przed konwersją)'; CS: 'Kontrast (před převodem)';
     FR: 'Contraste (avant conversion)'; DE: 'Kontrast (vor der Umwandlung)'; IT: 'Contrasto (prima della conversione)';
     ES: 'Contraste (antes de la conversión)'; PT: 'Contraste (antes da conversão)'; AF: 'Kontras (voor omskakeling)'),
    (EN: 'Red'; PL: 'Czerwony'; CS: 'Červená';
     FR: 'Rouge'; DE: 'Rot'; IT: 'Rosso';
     ES: 'Rojo'; PT: 'Vermelho'; AF: 'Rooi'),
    (EN: 'Green'; PL: 'Zielony'; CS: 'Zelená';
     FR: 'Vert'; DE: 'Grün'; IT: 'Verde';
     ES: 'Verde'; PT: 'Verde'; AF: 'Groen'),
    (EN: 'Hue'; PL: 'Odcień'; CS: 'Odstín';
     FR: 'Teinte'; DE: 'Farbton'; IT: 'Tonalità';
     ES: 'Tono'; PT: 'Tonalidade'; AF: 'Tint'),
    (EN: 'Saturation'; PL: 'Nasycenie'; CS: 'Sytost';
     FR: 'Saturation'; DE: 'Sättigung'; IT: 'Saturazione';
     ES: 'Saturación'; PT: 'Saturação'; AF: 'Versadiging'),
    (EN: 'Gamma'; PL: 'Gamma'; CS: 'Gama';
     FR: 'Gamma'; DE: 'Gamma'; IT: 'Gamma';
     ES: 'Gamma'; PT: 'Gama'; AF: 'Gamma'),
    (EN: 'Strength'; PL: 'Siła'; CS: 'Síla';
     FR: 'Force'; DE: 'Stärke'; IT: 'Intensità';
     ES: 'Intensidad'; PT: 'Intensidade'; AF: 'Sterkte'),
    (EN: 'Threshold'; PL: 'Próg'; CS: 'Práh';
     FR: 'Seuil'; DE: 'Schwellwert'; IT: 'Soglia';
     ES: 'Umbral'; PT: 'Limiar'; AF: 'Drempel'),
    (EN: 'Angle'; PL: 'Kąt'; CS: 'Úhel';
     FR: 'Angle'; DE: 'Winkel'; IT: 'Angolo';
     ES: 'Ángulo'; PT: 'Ângulo'; AF: 'Hoek'),
    (EN: 'Cell size'; PL: 'Wielkość komórki'; CS: 'Velikost buňky';
     FR: 'Taille de cellule'; DE: 'Zellgröße'; IT: 'Dimensione cella';
     ES: 'Tamaño de celda'; PT: 'Tamanho da célula'; AF: 'Selgrootte'),
    (EN: 'Thickness'; PL: 'Grubość'; CS: 'Tloušťka';
     FR: 'Épaisseur'; DE: 'Stärke'; IT: 'Spessore';
     ES: 'Grosor'; PT: 'Espessura'; AF: 'Dikte'),
    (EN: 'Dot size'; PL: 'Wielkość kropek'; CS: 'Velikost bodu';
     FR: 'Taille des points'; DE: 'Punktgröße'; IT: 'Dimensione punto';
     ES: 'Tamaño del punto'; PT: 'Tamanho do ponto'; AF: 'Kolgrootte'),
    (EN: 'Radius'; PL: 'Promień'; CS: 'Poloměr';
     FR: 'Rayon'; DE: 'Radius'; IT: 'Raggio';
     ES: 'Radio'; PT: 'Raio'; AF: 'Radius'),
    (EN: 'Unknown'; PL: 'Nieznany'; CS: 'Neznámé';
     FR: 'Inconnu'; DE: 'Unbekannt'; IT: 'Sconosciuto';
     ES: 'Desconocido'; PT: 'Desconhecido'; AF: 'Onbekend'),
    (EN: 'Information'; PL: 'Informacja'; CS: 'Informace';
     FR: 'Informations'; DE: 'Information'; IT: 'Informazioni';
     ES: 'Información'; PT: 'Informação'; AF: 'Inligting'),
    (EN: 'Name:'; PL: 'Nazwa:'; CS: 'Název:';
     FR: 'Nom :'; DE: 'Name:'; IT: 'Nome:';
     ES: 'Nombre:'; PT: 'Nome:'; AF: 'Naam:'),
    (EN: 'Alpha channel:'; PL: 'Kanał Alfa:'; CS: 'Alfa kanál:';
     FR: 'Canal alpha :'; DE: 'Alphakanal:'; IT: 'Canale alfa:';
     ES: 'Canal alfa:'; PT: 'Canal alfa:'; AF: 'Alfa-kanaal:'),
    (EN: 'Width:'; PL: 'Szerokość:'; CS: 'Šířka:';
     FR: 'Largeur :'; DE: 'Breite:'; IT: 'Larghezza:';
     ES: 'Ancho:'; PT: 'Largura:'; AF: 'Breedte:'),
    (EN: 'Height:'; PL: 'Wysokość:'; CS: 'Výška:';
     FR: 'Hauteur :'; DE: 'Höhe:'; IT: 'Altezza:';
     ES: 'Alto:'; PT: 'Altura:'; AF: 'Hoogte:'),
    (EN: 'Size:'; PL: 'Wielkość:'; CS: 'Velikost:';
     FR: 'Taille :'; DE: 'Größe:'; IT: 'Dimensione:';
     ES: 'Tamaño:'; PT: 'Tamanho:'; AF: 'Grootte:'),
    (EN: 'Date:'; PL: 'Data:'; CS: 'Datum:';
     FR: 'Date :'; DE: 'Datum:'; IT: 'Data:';
     ES: 'Fecha:'; PT: 'Data:'; AF: 'Datum:'),
    (EN: 'Time:'; PL: 'Godzina:'; CS: 'Čas:';
     FR: 'Heure :'; DE: 'Zeit:'; IT: 'Ora:';
     ES: 'Hora:'; PT: 'Hora:'; AF: 'Tyd:'),
    (EN: 'Yes'; PL: 'Tak'; CS: 'Ano';
     FR: 'Oui'; DE: 'Ja'; IT: 'Sì';
     ES: 'Sí'; PT: 'Sim'; AF: 'Ja'),
    (EN: 'No'; PL: 'Nie'; CS: 'Ne';
     FR: 'Non'; DE: 'Nein'; IT: 'No';
     ES: 'No'; PT: 'Não'; AF: 'Nee'),
    (EN: 'Thumbnail'; PL: 'Miniatura'; CS: 'Náhled';
     FR: 'Miniature'; DE: 'Vorschaubild'; IT: 'Miniatura';
     ES: 'Miniatura'; PT: 'Miniatura'; AF: 'Kleinkiekie'),
    (EN: 'Select size:'; PL: 'Wybierz rozmiar:'; CS: 'Vyberte velikost:';
     FR: 'Choisir la taille :'; DE: 'Größe auswählen:'; IT: 'Seleziona dimensione:';
     ES: 'Seleccionar tamaño:'; PT: 'Selecionar tamanho:'; AF: 'Kies grootte:'),
    (EN: '100 px'; PL: '100 px'; CS: '100 px';
     FR: '100 px'; DE: '100 px'; IT: '100 px';
     ES: '100 px'; PT: '100 px'; AF: '100 px'),
    (EN: '200 px'; PL: '200 px'; CS: '200 px';
     FR: '200 px'; DE: '200 px'; IT: '200 px';
     ES: '200 px'; PT: '200 px'; AF: '200 px'),
    (EN: '320 x 240'; PL: '320 x 240'; CS: '320 x 240';
     FR: '320 x 240'; DE: '320 x 240'; IT: '320 x 240';
     ES: '320 x 240'; PT: '320 x 240'; AF: '320 x 240'),
    (EN: '640 x 480'; PL: '640 x 480'; CS: '640 x 480';
     FR: '640 x 480'; DE: '640 x 480'; IT: '640 x 480';
     ES: '640 x 480'; PT: '640 x 480'; AF: '640 x 480'),
    (EN: 'Done'; PL: 'Gotowe'; CS: 'Hotovo';
     FR: 'Terminé'; DE: 'Fertig'; IT: 'Fatto';
     ES: 'Hecho'; PT: 'Concluído'; AF: 'Klaar'),
    (EN: 'Thumbnail saved.'; PL: 'Miniatura zapisana'; CS: 'Náhled uložen.';
     FR: 'Vignette enregistrée.'; DE: 'Vorschaubild gespeichert.'; IT: 'Miniatura salvata.';
     ES: 'Miniatura guardada.'; PT: 'Miniatura guardada.'; AF: 'Kleinkiekie gestoor.'),
    (EN: 'Save thumbnail as'; PL: 'Zapisz miniaturę jako'; CS: 'Uložit náhled jako';
     FR: 'Enregistrer la vignette sous'; DE: 'Vorschaubild speichern unter'; IT: 'Salva miniatura con nome';
     ES: 'Guardar miniatura como'; PT: 'Guardar miniatura como'; AF: 'Stoor kleinkiekie as'),
    (EN: 'Quality (1-100):'; PL: 'Jakość (1–100):'; CS: 'Kvalita (1-100):';
     FR: 'Qualité (1-100) :'; DE: 'Qualität (1-100):'; IT: 'Qualità (1-100):';
     ES: 'Calidad (1-100):'; PT: 'Qualidade (1-100):'; AF: 'Gehalte (1-100):'),
    (EN: 'Normal'; PL: 'Normalna'; CS: 'Normální';
     FR: 'Normal'; DE: 'Normal'; IT: 'Normale';
     ES: 'Normal'; PT: 'Normal'; AF: 'Normaal'),
    (EN: 'Multiply'; PL: 'Mnożenie'; CS: 'Násobení';
     FR: 'Multiplier'; DE: 'Multiplizieren'; IT: 'Moltiplica';
     ES: 'Multiplicar'; PT: 'Multiplicar'; AF: 'Vermenigvuldig'),
    (EN: 'Screen'; PL: 'Ekran'; CS: 'Obrazovka';
     FR: 'Écran'; DE: 'Negativ multiplizieren'; IT: 'Schermo';
     ES: 'Pantalla'; PT: 'Ecrã'; AF: 'Skerm'),
    (EN: 'Overlay'; PL: 'Nakładka'; CS: 'Překrytí';
     FR: 'Superposition'; DE: 'Überlagern'; IT: 'Sovrapponi';
     ES: 'Superposición'; PT: 'Sobrepor'; AF: 'Oorleg'),
    (EN: 'Soft Light'; PL: 'Miękkie światło'; CS: 'Měkké světlo';
     FR: 'Lumière douce'; DE: 'Weiches Licht'; IT: 'Luce soffusa';
     ES: 'Luz suave'; PT: 'Luz suave'; AF: 'Sagte Lig'),
    (EN: 'Darker'; PL: 'Ciemniejszy'; CS: 'Tmavší';
     FR: 'Plus sombre'; DE: 'Dunkler'; IT: 'Più scuro';
     ES: 'Más oscuro'; PT: 'Mais escuro'; AF: 'Donkerder'),
    (EN: 'Lighter'; PL: 'Jaśniejszy'; CS: 'Světlejší';
     FR: 'Plus clair'; DE: 'Heller'; IT: 'Più chiaro';
     ES: 'Más claro'; PT: 'Mais claro'; AF: 'Ligter'),
    (EN: 'Background (original)'; PL: 'Tło (oryginał)'; CS: 'Pozadí (originál)';
     FR: 'Arrière-plan (original)'; DE: 'Hintergrund (Original)'; IT: 'Sfondo (originale)';
     ES: 'Fondo (original)'; PT: 'Fundo (original)'; AF: 'Agtergrond (oorspronklik)'),
    (EN: 'Crimson + Cyan'; PL: 'Karmazyn + Cyjan'; CS: 'Karmínová + Azurová';
     FR: 'Cramoisi + Cyan'; DE: 'Cyjan + Magenta'; IT: 'Cremisi + Ciano';
     ES: 'Carmesí + Cian'; PT: 'Carmesim + Ciano'; AF: 'Karmosyn + Siaan'),
    (EN: 'Black + Yellow'; PL: 'Czarny + Żółty'; CS: 'Černá + Žlutá';
     FR: 'Noir + Jaune'; DE: 'Schwarz + Gelb'; IT: 'Nero + Giallo';
     ES: 'Negro + Amarillo'; PT: 'Preto + Amarelo'; AF: 'Swart + Geel'),
    (EN: 'Crimson + Cyan + Yellow'; PL: 'Karmazyn + Cyjan + Żółty'; CS: 'Karmínová + Azurová + Žlutá';
     FR: 'Cramoisi + Cyan + Jaune'; DE: 'Cyjan + Magenta + Gelb'; IT: 'Cremisi + Ciano + Giallo';
     ES: 'Carmesí + Cian + Amarillo'; PT: 'Carmesim + Ciano + Amarelo'; AF: 'Karmosyn + Siaan + Geel'),
    (EN: 'Black + Crimson + Yellow'; PL: 'Czerń + Karmazyn + Żółty'; CS: 'Černá + Karmínová + Žlutá';
     FR: 'Noir + Cramoisi + Jaune'; DE: 'Schwarz + Magenta + Gelb'; IT: 'Nero + Cremisi + Giallo';
     ES: 'Negro + Carmesí + Amarillo'; PT: 'Preto + Carmesim + Amarelo'; AF: 'Swart + Karmosyn + Geel'),
    (EN: 'CMYK (4 colours)'; PL: 'CMYK (4 kolory)'; CS: 'CMYK (4 barvy)';
     FR: 'CMJN (4 couleurs)'; DE: 'CMYK (4 Farben)'; IT: 'CMYK (4 colori)';
     ES: 'CMYK (4 colores)'; PT: 'CMYK (4 cores)'; AF: 'CMYK (4 kleure)'),
    (EN: 'Select equalisation mode:'; PL: 'Wybierz tryb wyrównania:'; CS: 'Vyberte režim vyrovnání:';
     FR: 'Choisir le mode d’égalisation :'; DE: 'Entzerrungsmodus auswählen:'; IT: 'Seleziona modalità di equalizzazione:';
     ES: 'Seleccionar modo de ecualización:'; PT: 'Selecionar modo de equalização:'; AF: 'Kies egalisasiemodus:'),
    (EN: 'Luminance'; PL: 'Luminancja'; CS: 'Jas';
     FR: 'Luminance'; DE: 'Luminanz'; IT: 'Luminanza';
     ES: 'Luminancia'; PT: 'Luminância'; AF: 'Luminessensie'),
    (EN: 'All'; PL: 'Wszystkie'; CS: 'Vše';
     FR: 'Tous'; DE: 'Alle'; IT: 'Tutti';
     ES: 'Todos'; PT: 'Todos'; AF: 'Alles'),
    (EN: 'Histogram'; PL: 'Histogram'; CS: 'Histogram';
     FR: 'Histogramme'; DE: 'Histogramm'; IT: 'Istogramma';
     ES: 'Histograma'; PT: 'Histograma'; AF: 'Histogram'),
    (EN: 'Keyboard shortcuts'; PL: 'Skróty klawiszowe'; CS: 'Klávesové zkratky';
     FR: 'Raccourcis clavier'; DE: 'Tastenkombinationen'; IT: 'Scorciatoie da tastiera';
     ES: 'Atajos de teclado'; PT: 'Atalhos de teclado'; AF: 'Sleutelbordkortpaaie'),
    (EN: 'Macro'; PL: 'Makro'; CS: 'Makro';
     FR: 'Macro'; DE: 'Makro'; IT: 'Macro';
     ES: 'Macro'; PT: 'Macro'; AF: 'Makro'),
    (EN: 'Start recording'; PL: 'Rozpocznij nagrywanie'; CS: 'Spustit nahrávání';
     FR: 'Démarrer l’enregistrement'; DE: 'Aufnahme starten'; IT: 'Avvia registrazione';
     ES: 'Iniciar grabación'; PT: 'Iniciar gravação'; AF: 'Begin opname'),
    (EN: 'Stop and save'; PL: 'Zatrzymaj i zapisz'; CS: 'Zastavit a uložit';
     FR: 'Arrêter et enregistrer'; DE: 'Stoppen und speichern'; IT: 'Arresta e salva';
     ES: 'Detener y guardar'; PT: 'Parar e guardar'; AF: 'Stop en stoor'),
    (EN: 'Cancel recording'; PL: 'Anuluj nagrywanie'; CS: 'Zrušit nahrávání';
     FR: 'Annuler l’enregistrement'; DE: 'Aufnahme abbrechen'; IT: 'Annulla registrazione';
     ES: 'Cancelar grabación'; PT: 'Cancelar gravação'; AF: 'Kanselleer opname'),
    (EN: 'Manage macros...'; PL: 'Zarządzanie makrami...'; CS: 'Spravovat makra...';
     FR: 'Gérer les macros…'; DE: 'Makros verwalten...'; IT: 'Gestisci macro...';
     ES: 'Administrar macros...'; PT: 'Gerir macros...'; AF: 'Bestuur makro''s...'),
    (EN: 'Macros'; PL: 'Makra'; CS: 'Makra';
     FR: 'Macros'; DE: 'Makros'; IT: 'Macro';
     ES: 'Macros'; PT: 'Macros'; AF: 'Makro''s'),
    (EN: 'Play'; PL: 'Odtwórz'; CS: 'Spustit';
     FR: 'Lire'; DE: 'Abspielen'; IT: 'Riproduci';
     ES: 'Reproducir'; PT: 'Reproduzir'; AF: 'Speel'),
    (EN: 'Save macro'; PL: 'Zapisz makro'; CS: 'Uložit makro';
     FR: 'Enregistrer la macro'; DE: 'Makro speichern'; IT: 'Salva macro';
     ES: 'Guardar macro'; PT: 'Guardar macro'; AF: 'Stoor makro'),
    (EN: 'Macro name:'; PL: 'Nazwa makra:'; CS: 'Název makra:';
     FR: 'Nom de la macro :'; DE: 'Makroname:'; IT: 'Nome macro:';
     ES: 'Nombre de la macro:'; PT: 'Nome da macro:'; AF: 'Makronaam:'),
    (EN: 'Recording is already active.'; PL: 'Nagrywanie jest już aktywne.'; CS: 'Nahrávání je již aktivní.';
     FR: 'L’enregistrement est déjà actif.'; DE: 'Aufnahme ist bereits aktiv.'; IT: 'La registrazione è già attiva.';
     ES: 'La grabación ya está activa.'; PT: 'A gravação já está ativa.'; AF: 'Opname is reeds aktief.'),
    (EN: 'Add this step to macro?'; PL: 'Dodać ten krok do makra?'; CS: 'Přidat tento krok do makra?';
     FR: 'Ajouter cette étape à la macro ?'; DE: 'Diesen Schritt zum Makro hinzufügen?'; IT: 'Aggiungere questo passaggio alla macro?';
     ES: '¿Añadir este paso a la macro?'; PT: 'Adicionar este passo à macro?'; AF: 'Voeg hierdie stap by makro?'),
    (EN: 'Yes|No'; PL: 'Tak|Nie'; CS: 'Ano|Ne';
     FR: 'Oui|Non'; DE: 'Ja|Nein'; IT: 'Sì|No';
     ES: 'Sí|No'; PT: 'Sim|Não'; AF: 'Ja|Nee'),
    (EN: 'Recording is not active.'; PL: 'Nagrywanie nie jest aktywne.'; CS: 'Nahrávání není aktivní.';
     FR: 'L’enregistrement n’est pas actif.'; DE: 'Aufnahme ist nicht aktiv.'; IT: 'La registrazione non è attiva.';
     ES: 'La grabación no está activa.'; PT: 'A gravação não está ativa.'; AF: 'Opname is nie aktief nie.'),
    (EN: 'No steps to save.'; PL: 'Brak kroków do zapisania.'; CS: 'Žádné kroky k uložení.';
     FR: 'Aucune étape à enregistrer.'; DE: 'Keine Schritte zum Speichern.'; IT: 'Nessun passaggio da salvare.';
     ES: 'No hay pasos para guardar.'; PT: 'Não há passos para guardar.'; AF: 'Geen stappe om te stoor nie.'),
    (EN: 'No image loaded.'; PL: 'Nie wczytano obrazu.'; CS: 'Není načten žádný obrázek.';
     FR: 'Aucune image chargée.'; DE: 'Kein Bild geladen.'; IT: 'Nessuna immagine caricata.';
     ES: 'No hay ninguna imagen cargada.'; PT: 'Nenhuma imagem carregada.'; AF: 'Geen beeld gelaai nie.'),
    (EN: 'steps'; PL: 'kroków'; CS: 'kroků';
     FR: 'étapes'; DE: 'Schritte'; IT: 'passaggi';
     ES: 'pasos'; PT: 'passos'; AF: 'stappe'),
    (EN: 'Recording macro'; PL: 'Nagrywanie makra'; CS: 'Nahrávání makra';
     FR: 'Enregistrement de la macro'; DE: 'Makro wird aufgenommen'; IT: 'Registrazione macro';
     ES: 'Grabación de macro'; PT: 'Gravação de macro'; AF: 'Makro-opname'),
    (EN: 'HAM6 - 16 colours + Hold-Modify'; PL: 'HAM6 — 16 kolorów + Hold-Modify'; CS: 'HAM6 - 16 barev + Hold-Modify';
     FR: 'HAM6 - 16 couleurs + Hold-Modify'; DE: 'HAM6 - 16 Farben + Hold-Modify'; IT: 'HAM6 - 16 colori + Hold-Modify';
     ES: 'HAM6 - 16 colores + Hold-Modify'; PT: 'HAM6 - 16 cores + Hold-Modify'; AF: 'HAM6 - 16 kleure + Hou-Wysig'),
    (EN: 'HAM8 - 64 colours + Hold-Modify'; PL: 'HAM8 — 64 kolory + Hold-Modify'; CS: 'HAM8 - 64 barev + Hold-Modify';
     FR: 'HAM8 - 64 couleurs + Hold-Modify'; DE: 'HAM8 - 64 Farben + Hold-Modify'; IT: 'HAM8 - 64 colori + Hold-Modify';
     ES: 'HAM8 - 64 colores + Hold-Modify'; PT: 'HAM8 - 64 cores + Hold-Modify'; AF: 'HAM8 - 64 kleure + Hou-Wysig'),
    (EN: 'HAM6 simulation (16 base colours with hold-modify modes)'; PL: 'Symulacja HAM6 (16 kolorów podstawowych z trybami hold-modify)'; CS: 'Simulace HAM6 (16 základních barev s režimy hold-modify)';
     FR: 'Simulation HAM6 (16 couleurs de base avec modes Hold-Modify)'; DE: 'HAM6-Simulation (16 Grundfarben mit Hold-Modify-Modi)'; IT: 'Simulazione HAM6 (16 colori base con modalità Hold-Modify)';
     ES: 'Simulación HAM6 (16 colores base con modos Hold-Modify)'; PT: 'Simulação HAM6 (16 cores base com modos Hold-Modify)'; AF: 'HAM6-simulasie (16 basiskleure met hou-wysig-modusse)'),
    (EN: 'HAM8 simulation (64 base colours with hold-modify modes)'; PL: 'Symulacja HAM8 (64 kolory podstawowe z trybami hold-modify)'; CS: 'Simulace HAM8 (64 základních barev s režimy hold-modify)';
     FR: 'Simulation HAM8 (64 couleurs de base avec modes Hold-Modify)'; DE: 'HAM8-Simulation (64 Grundfarben mit Hold-Modify-Modi)'; IT: 'Simulazione HAM8 (64 colori base con modalità Hold-Modify)';
     ES: 'Simulación HAM8 (64 colores base con modos Hold-Modify)'; PT: 'Simulação HAM8 (64 cores base com modos Hold-Modify)'; AF: 'HAM8-simulasie (64 basiskleure met hou-wysig-modusse)'),
    (EN: 'HAM6'; PL: 'HAM6'; CS: 'HAM6';
     FR: 'HAM6'; DE: 'HAM6'; IT: 'HAM6';
     ES: 'HAM6'; PT: 'HAM6'; AF: 'HAM6'),
    (EN: 'HAM8'; PL: 'HAM8'; CS: 'HAM8';
     FR: 'HAM8'; DE: 'HAM8'; IT: 'HAM8';
     ES: 'HAM8'; PT: 'HAM8'; AF: 'HAM8'),
    (EN: 'Crop to selection'; PL: 'Przycięcie do zaznaczenia'; CS: 'Oříznout na výběr';
     FR: 'Recadrer selon la sélection'; DE: 'Auf Auswahl zuschneiden'; IT: 'Ritaglia alla selezione';
     ES: 'Recortar a la selección'; PT: 'Recortar à seleção'; AF: 'Knip na seleksie'),
    (EN: 'Selection size...'; PL: 'Wymiary zaznaczenia...'; CS: 'Velikost výběru...';
     FR: 'Taille de la sélection…'; DE: 'Auswahlgröße...'; IT: 'Dimensione selezione...';
     ES: 'Tamaño de la selección...'; PT: 'Tamanho da seleção...'; AF: 'Seleksiegrootte...'),
    (EN: 'Save icon...'; PL: 'Zapisz ikonę...'; CS: 'Uložit ikonu...';
     FR: 'Enregistrer l’icône…'; DE: 'Symbol speichern...'; IT: 'Salva icona...';
     ES: 'Guardar icono...'; PT: 'Guardar ícone...'; AF: 'Stoor ikoon...'),
    (EN: 'Icon size:'; PL: 'Rozmiar ikony:'; CS: 'Velikost ikony:';
     FR: 'Taille de l’icône :'; DE: 'Symbolgröße:'; IT: 'Dimensione icona:';
     ES: 'Tamaño del icono:'; PT: 'Tamanho do ícone:'; AF: 'Ikoongrootte:'),
    (EN: 'Icon format:'; PL: 'Format ikony:'; CS: 'Formát ikony:';
     FR: 'Format de l’icône :'; DE: 'Symbolformat:'; IT: 'Formato icona:';
     ES: 'Formato del icono:'; PT: 'Formato do ícone:'; AF: 'Ikoonformaat:'),
    (EN: 'Icon saved.'; PL: 'Ikona zapisana.'; CS: 'Ikona uložena.';
     FR: 'Icône enregistrée.'; DE: 'Symbol gespeichert.'; IT: 'Icona salvata.';
     ES: 'Icono guardado.'; PT: 'Ícone guardado.'; AF: 'Ikoon gestoor.'),
    (EN: 'Warning: this effect is very demanding. For images above 6 MP processing may take 30-60 seconds.'; PL: 'Ten efekt jest bardzo wymagający obliczeniowo.\nDla zdjęć powyżej 6 MP czas może przekroczyć 30–60 sekund.'; CS: 'Varování: tento efekt je velmi náročný. U obrázků nad 6 MP může zpracování trvat 30-60 sekund.';
     FR: 'Attention : cet effet est très exigeant. Pour les images de plus de 6 MP, le traitement peut prendre de 30 à 60 secondes.'; DE: 'Warnung: Dieser Effekt ist sehr aufwendig. Bei Bildern über 6 MP kann die Verarbeitung 30-60 Sekunden dauern.'; IT: 'Avviso: questo effetto richiede molte risorse. Per immagini superiori a 6 MP l''elaborazione può richiedere da 30 a 60 secondi.';
     ES: 'Advertencia: este efecto requiere muchos recursos. En imágenes de más de 6 MP el procesamiento puede tardar entre 30 y 60 segundos.'; PT: 'Aviso: este efeito exige muitos recursos. Para imagens com mais de 6 MP, o processamento pode demorar entre 30 e 60 segundos.'; AF: 'Waarskuwing: hierdie effek is baie veeleisend. Vir beelde bo 6 MP kan verwerking 30-60 sekondes neem.'),
    (EN: 'Continue'; PL: 'Kontynuuj'; CS: 'Pokračovat';
     FR: 'Continuer'; DE: 'Fortsetzen'; IT: 'Continua';
     ES: 'Continuar'; PT: 'Continuar'; AF: 'Gaan voort'),
    (EN: 'Glow...'; PL: 'Blask...'; CS: 'Záře...';
     FR: 'Lueur…'; DE: 'Glühen...'; IT: 'Bagliore...';
     ES: 'Resplandor...'; PT: 'Brilho difuso...'; AF: 'Gloed...'),
    (EN: 'Glow radius:'; PL: 'Promień poświaty:'; CS: 'Poloměr záře:';
     FR: 'Rayon de la lueur :'; DE: 'Glühradius:'; IT: 'Raggio del bagliore:';
     ES: 'Radio del resplandor:'; PT: 'Raio do brilho difuso:'; AF: 'Gloedradius:'),
    (EN: 'Copper...'; PL: 'Copper...'; CS: 'Copper...';
     FR: 'Copper…'; DE: 'Copper...'; IT: 'Copper...';
     ES: 'Copper...'; PT: 'Copper...'; AF: 'Copper...'),
    (EN: 'Coloured horizontal bands blended into the image'; PL: 'Kolorowe poziome pasy przenikające się z obrazem'; CS: 'Barevné vodorovné pruhy prolínající se s obrazem';
     FR: 'Bandes horizontales colorées fondues dans l’image'; DE: 'Farbige waagerechte Streifen, die mit dem Bild verschmelzen'; IT: 'Bande orizzontali colorate fuse con l''immagine';
     ES: 'Franjas horizontales de colores fundidas con la imagen'; PT: 'Faixas horizontais coloridas fundidas com a imagem'; AF: 'Gekleurde horisontale bande wat met die beeld meng'),
    (EN: 'Agony (gradient)...'; PL: 'Agony (gradient)...'; CS: 'Agony (přechod)...';
     FR: 'Agony (dégradé)…'; DE: 'Agony (Verlauf)...'; IT: 'Agony (gradiente)...';
     ES: 'Agony (degradado)...'; PT: 'Agony (gradiente)...'; AF: 'Agony (gradiënt)...'),
    (EN: 'Gradient modelled on the background in the game Agony'; PL: 'Gradient na wzór tła z gry Agony'; CS: 'Přechod podle pozadí ze hry Agony';
     FR: 'Dégradé inspiré de l’arrière-plan du jeu Agony'; DE: 'Verlauf nach dem Vorbild des Hintergrunds aus dem Spiel Agony'; IT: 'Gradiente ispirato allo sfondo del gioco Agony';
     ES: 'Degradado inspirado en el fondo del juego Agony'; PT: 'Gradiente inspirado no fundo do jogo Agony'; AF: 'Gradiënt na die voorbeeld van die agtergrond in die speletjie Agony'),
    (EN: 'Save as Windows icon...'; PL: 'Zapisz jako ikonę Windows...'; CS: 'Uložit jako ikonu Windows...';
     FR: 'Enregistrer comme icône Windows…'; DE: 'Als Windows-Symbol speichern...'; IT: 'Salva come icona di Windows...';
     ES: 'Guardar como icono de Windows...'; PT: 'Guardar como ícone do Windows...'; AF: 'Stoor as Windows-ikoon...'),
    (EN: 'JPEG 2000 quality (0-100, 100=lossless):'; PL: 'Jakość zapisu JPEG 2000 (0–100, 100=bezstratny):'; CS: 'Kvalita JPEG 2000 (0-100, 100=bezeztrátové):';
     FR: 'Qualité JPEG 2000 (0-100, 100 = sans perte) :'; DE: 'JPEG-2000-Qualität (0-100, 100=verlustfrei):'; IT: 'Qualità JPEG 2000 (0-100, 100 = senza perdita):';
     ES: 'Calidad JPEG 2000 (0-100, 100 = sin pérdidas):'; PT: 'Qualidade JPEG 2000 (0-100, 100 = sem perdas):'; AF: 'JPEG 2000-gehalte (0-100, 100=verliesloos):'),
    (EN: 'Incorrect development...'; PL: 'Błędne wywołanie...'; CS: 'Nesprávné vyvolání...';
     FR: 'Développement incorrect…'; DE: 'Fehlentwicklung...'; IT: 'Sviluppo errato...';
     ES: 'Revelado incorrecto...'; PT: 'Revelação incorreta...'; AF: 'Verkeerde ontwikkeling...'),
    (EN: 'Incorrect development — E-6/C-41 simulation'; PL: 'Nieprawidłowe wywołanie — symulacja E-6/C-41'; CS: 'Nesprávné vyvolání — simulace E-6/C-41';
     FR: 'Développement incorrect — simulation E-6/C-41'; DE: 'Fehlentwicklung — E-6/C-41-Simulation'; IT: 'Sviluppo errato — simulazione E-6/C-41';
     ES: 'Revelado incorrecto — simulación E-6/C-41'; PT: 'Revelação incorreta — simulação E-6/C-41'; AF: 'Verkeerde ontwikkeling - E-6/C-41-simulasie'),
    (EN: 'Save icon package (ZIP)...'; PL: 'Zapisz pakiet ikon (ZIP)...'; CS: 'Uložit balíček ikon (ZIP)...';
     FR: 'Enregistrer le pack d’icônes (ZIP)…'; DE: 'Symbolpaket (ZIP) speichern...'; IT: 'Salva pacchetto di icone (ZIP)...';
     ES: 'Guardar paquete de iconos (ZIP)...'; PT: 'Guardar pacote de ícones (ZIP)...'; AF: 'Stoor ikoonpakket (ZIP)...'),
    (EN: 'Rename'; PL: 'Zmień nazwę'; CS: 'Přejmenovat';
     FR: 'Renommer'; DE: 'Umbenennen'; IT: 'Rinomina';
     ES: 'Renombrar'; PT: 'Mudar nome'; AF: 'Hernoem'),
    (EN: 'Language...'; PL: 'Język...'; CS: 'Jazyk...';
     FR: 'Langue…'; DE: 'Sprache...'; IT: 'Lingua...';
     ES: 'Idioma...'; PT: 'Idioma...'; AF: 'Taal...'),
    (EN: 'Settings'; PL: 'Ustawienia'; CS: 'Nastavení';
     FR: 'Paramètres'; DE: 'Einstellungen'; IT: 'Impostazioni';
     ES: 'Configuración'; PT: 'Definições'; AF: 'Instellings'),
    (EN: 'Export quality...'; PL: 'Jakość zapisu...'; CS: 'Kvalita exportu...';
     FR: 'Qualité d’exportation…'; DE: 'Exportqualität...'; IT: 'Qualità di esportazione...';
     ES: 'Calidad de exportación...'; PT: 'Qualidade de exportação...'; AF: 'Uitvoergehalte...'),
    (EN: 'Icon package'; PL: 'Pakiet ikon'; CS: 'Balíček ikon';
     FR: 'Pack d’icônes'; DE: 'Symbolpaket'; IT: 'Pacchetto di icone';
     ES: 'Paquete de iconos'; PT: 'Pacote de ícones'; AF: 'Ikoonpakket'),
    (EN: 'No size selected.'; PL: 'Nie wybrano rozmiaru.'; CS: 'Není vybrána velikost.';
     FR: 'Aucune taille sélectionnée.'; DE: 'Keine Größe ausgewählt.'; IT: 'Nessuna dimensione selezionata.';
     ES: 'No se ha seleccionado ningún tamaño.'; PT: 'Nenhum tamanho selecionado.'; AF: 'Geen grootte gekies nie.'),
    (EN: 'Icon package saved to:'; PL: 'Pakiet ikon zapisano do:'; CS: 'Balíček ikon uložen do:';
     FR: 'Pack d’icônes enregistré dans :'; DE: 'Symbolpaket gespeichert unter:'; IT: 'Pacchetto di icone salvato in:';
     ES: 'Paquete de iconos guardado en:'; PT: 'Pacote de ícones guardado em:'; AF: 'Ikoonpakket gestoor na:'),
    (EN: 'Compression:'; PL: 'Kompresja:'; CS: 'Komprese:';
     FR: 'Compression :'; DE: 'Komprimierung:'; IT: 'Compressione:';
     ES: 'Compresión:'; PT: 'Compressão:'; AF: 'Kompressie:'),
    (EN: 'Select platform:'; PL: 'Wybierz platformę:'; CS: 'Vyberte platformu:';
     FR: 'Choisir la plateforme :'; DE: 'Plattform auswählen:'; IT: 'Seleziona piattaforma:';
     ES: 'Seleccionar plataforma:'; PT: 'Selecionar plataforma:'; AF: 'Kies platform:'),
    (EN: 'Select format:'; PL: 'Wybierz format:'; CS: 'Vyberte formát:';
     FR: 'Choisir le format :'; DE: 'Format auswählen:'; IT: 'Seleziona formato:';
     ES: 'Seleccionar formato:'; PT: 'Selecionar formato:'; AF: 'Kies formaat:'),
    (EN: 'Reset'; PL: 'Resetuj'; CS: 'Resetovat';
     FR: 'Réinitialiser'; DE: 'Zurücksetzen'; IT: 'Ripristina';
     ES: 'Restablecer'; PT: 'Repor'; AF: 'Stel terug'),
    (EN: 'Save current image as an icon'; PL: 'Zapisz bieżący obraz jako ikonę'; CS: 'Uložit aktuální obrázek jako ikonu';
     FR: 'Enregistrer l’image actuelle comme icône'; DE: 'Aktuelles Bild als Symbol speichern'; IT: 'Salva l''immagine corrente come icona';
     ES: 'Guardar la imagen actual como icono'; PT: 'Guardar a imagem atual como ícone'; AF: 'Stoor huidige beeld as ''n ikoon'),
    (EN: 'Save icons in multiple sizes as a ZIP archive'; PL: 'Zapisz ikony w wielu rozmiarach jako archiwum ZIP'; CS: 'Uložit ikony ve více velikostech jako ZIP archiv';
     FR: 'Enregistrer des icônes de plusieurs tailles dans une archive ZIP'; DE: 'Symbole in mehreren Größen als ZIP-Archiv speichern'; IT: 'Salva icone di più dimensioni in un archivio ZIP';
     ES: 'Guardar iconos de varios tamaños en un archivo ZIP'; PT: 'Guardar ícones em vários tamanhos num ficheiro ZIP'; AF: 'Stoor ikone in verskeie groottes as ''n ZIP-argief'),
    (EN: 'Start recording a macro'; PL: 'Rozpocznij nagrywanie makra'; CS: 'Spustit nahrávání makra';
     FR: 'Démarrer l’enregistrement d’une macro'; DE: 'Makroaufnahme starten'; IT: 'Avvia la registrazione di una macro';
     ES: 'Iniciar la grabación de una macro'; PT: 'Iniciar gravação de uma macro'; AF: 'Begin opname van makro'),
    (EN: 'Stop recording and save the macro'; PL: 'Zatrzymaj nagrywanie i zapisz makro'; CS: 'Zastavit nahrávání a uložit makro';
     FR: 'Arrêter l’enregistrement et enregistrer la macro'; DE: 'Aufnahme stoppen und Makro speichern'; IT: 'Arresta la registrazione e salva la macro';
     ES: 'Detener la grabación y guardar la macro'; PT: 'Parar a gravação e guardar a macro'; AF: 'Stop opname en stoor die makro'),
    (EN: 'Cancel recording without saving'; PL: 'Anuluj nagrywanie bez zapisywania'; CS: 'Zrušit nahrávání bez uložení';
     FR: 'Annuler l’enregistrement sans enregistrer'; DE: 'Aufnahme abbrechen ohne zu speichern'; IT: 'Annulla la registrazione senza salvare';
     ES: 'Cancelar la grabación sin guardar'; PT: 'Cancelar a gravação sem guardar'; AF: 'Kanselleer opname sonder om te stoor'),
    (EN: 'Play, rename or delete macros'; PL: 'Odtwarzanie, zmiana nazwy i usuwanie makr'; CS: 'Spustit, přejmenovat nebo smazat makra';
     FR: 'Lire, renommer ou supprimer des macros'; DE: 'Makros abspielen, umbenennen oder löschen'; IT: 'Riproduci, rinomina o elimina macro';
     ES: 'Reproducir, renombrar o eliminar macros'; PT: 'Reproduzir, mudar nome ou eliminar macros'; AF: 'Speel, hernoem of vee makro''s uit'),
    (EN: 'Change application language'; PL: 'Zmiana języka programu'; CS: 'Změnit jazyk aplikace';
     FR: 'Changer la langue de l’application'; DE: 'Anwendungssprache ändern'; IT: 'Cambia la lingua dell''applicazione';
     ES: 'Cambiar el idioma de la aplicación'; PT: 'Alterar o idioma da aplicação'; AF: 'Verander programtaal'),
    (EN: 'Set JPEG, WebP and TIFF export quality'; PL: 'Ustawienie jakości zapisu JPEG, WebP i TIFF'; CS: 'Nastavit kvalitu exportu JPEG, WebP a TIFF';
     FR: 'Définir la qualité d’exportation JPEG, WebP et TIFF'; DE: 'JPEG-, WebP- und TIFF-Exportqualität festlegen'; IT: 'Imposta la qualità di esportazione di JPEG, WebP e TIFF';
     ES: 'Configurar la calidad de exportación de JPEG, WebP y TIFF'; PT: 'Definir a qualidade de exportação de JPEG, WebP e TIFF'; AF: 'Stel JPEG-, WebP- en TIFF-uitvoergehalte'),
    (EN: 'About Fotografista'; PL: 'O programie Fotografista'; CS: 'O programu Fotografista';
     FR: 'À propos de Fotografista'; DE: 'Über Fotografista'; IT: 'Informazioni su Fotografista';
     ES: 'Acerca de Fotografista'; PT: 'Acerca do Fotografista'; AF: 'Oor Fotografista'),
    (EN: 'Show keyboard shortcuts'; PL: 'Pokaż skróty klawiszowe'; CS: 'Zobrazit klávesové zkratky';
     FR: 'Afficher les raccourcis clavier'; DE: 'Tastenkombinationen anzeigen'; IT: 'Mostra scorciatoie da tastiera';
     ES: 'Mostrar atajos de teclado'; PT: 'Mostrar atalhos de teclado'; AF: 'Wys sleutelbordkortpaaie'),
    (EN: 'Interface...'; PL: 'Interfejs...'; CS: 'Rozhraní...';
     FR: 'Interface…'; DE: 'Oberfläche...'; IT: 'Interfaccia...';
     ES: 'Interfaz...'; PT: 'Interface...'; AF: 'Koppelvlak...'),
    (EN: 'Interface settings'; PL: 'Ustawienia interfejsu'; CS: 'Nastavení rozhraní';
     FR: 'Paramètres de l’interface'; DE: 'Oberflächeneinstellungen'; IT: 'Impostazioni dell''interfaccia';
     ES: 'Configuración de la interfaz'; PT: 'Definições da interface'; AF: 'Koppelvlakinstellings'),
    (EN: 'Interface'; PL: 'Interfejs'; CS: 'Rozhraní';
     FR: 'Interface'; DE: 'Oberfläche'; IT: 'Interfaccia';
     ES: 'Interfaz'; PT: 'Interface'; AF: 'Koppelvlak'),
    (EN: 'Canvas background colour (only with the "Windows" theme):'; PL: 'Kolor tła kanwy (tylko z motywem „Windows”):'; CS: 'Barva pozadí plátna (pouze s motivem „Windows“):';
     FR: 'Couleur de fond de la zone de travail (uniquement avec le thème « Windows ») :'; DE: 'Hintergrundfarbe der Leinwand (nur mit dem Design „Windows“):'; IT: 'Colore di sfondo dell''area di lavoro (solo con il tema «Windows»):';
     ES: 'Color de fondo del lienzo (solo con el tema «Windows»):'; PT: 'Cor de fundo da área de trabalho (apenas com o tema «Windows»):'; AF: 'Doek agtergrondkleur (slegs met die "Windows"-tema):'),
    (EN: 'Open image'; PL: 'Otwórz obraz'; CS: 'Otevřít obrázek';
     FR: 'Ouvrir une image'; DE: 'Bild öffnen'; IT: 'Apri immagine';
     ES: 'Abrir imagen'; PT: 'Abrir imagem'; AF: 'Maak beeld oop'),
    (EN: 'All files'; PL: 'Wszystkie pliki'; CS: 'Všechny soubory';
     FR: 'Tous les fichiers'; DE: 'Alle Dateien'; IT: 'Tutti i file';
     ES: 'Todos los archivos'; PT: 'Todos os ficheiros'; AF: 'Alle lêers'),
    (EN: 'Clipboard'; PL: 'Schowek'; CS: 'Schránka';
     FR: 'Presse-papiers'; DE: 'Zwischenablage'; IT: 'Appunti';
     ES: 'Portapapeles'; PT: 'Área de transferência'; AF: 'Knipbord'),
    (EN: 'Pasted'; PL: 'Wklejono'; CS: 'Vloženo';
     FR: 'Collé'; DE: 'Eingefügt'; IT: 'Incollato';
     ES: 'Pegado'; PT: 'Colado'; AF: 'Geplak'),
    (EN: 'LZW'; PL: 'LZW'; CS: 'LZW';
     FR: 'LZW'; DE: 'LZW'; IT: 'LZW';
     ES: 'LZW'; PT: 'LZW'; AF: 'LZW'),
    (EN: 'Flate'; PL: 'Flate'; CS: 'Flate';
     FR: 'Flate'; DE: 'Flate'; IT: 'Flate';
     ES: 'Flate'; PT: 'Flate'; AF: 'Flate'),
    (EN: 'JPEG'; PL: 'JPEG'; CS: 'JPEG';
     FR: 'JPEG'; DE: 'JPEG'; IT: 'JPEG';
     ES: 'JPEG'; PT: 'JPEG'; AF: 'JPEG'),
    (EN: 'New name:'; PL: 'Nowa nazwa'; CS: 'Nový název:';
     FR: 'Nouveau nom :'; DE: 'Neuer Name:'; IT: 'Nuovo nome:';
     ES: 'Nombre nuevo:'; PT: 'Novo nome:'; AF: 'Nuwe naam:'),
    (EN: 'Language / Language'; PL: 'Język / Language'; CS: 'Jazyk / Language';
     FR: 'Langue / Language'; DE: 'Sprache / Language'; IT: 'Lingua / Language';
     ES: 'Idioma / Language'; PT: 'Idioma / Language'; AF: 'Taal / Language'),
    (EN: 'Polski (Polish)'; PL: 'Polski'; CS: 'Polski (Polština)';
     FR: 'Polski (Polonais)'; DE: 'Polski (Polnisch)'; IT: 'Polski (Polacco)';
     ES: 'Polski (Polaco)'; PT: 'Polski (Polonês)'; AF: 'Polski (Pools)'),
    (EN: 'English'; PL: 'English (angielski)'; CS: 'English (Angličtina)';
     FR: 'English (Anglais)'; DE: 'English (Englisch)'; IT: 'English (Inglese)';
     ES: 'English (Inglés)'; PT: 'English (Inglês)'; AF: 'English (Engels)'),
    (EN: 'Selection size'; PL: 'Wymiary zaznaczenia'; CS: 'Velikost výběru';
     FR: 'Taille de la sélection'; DE: 'Auswahlgröße'; IT: 'Dimensione selezione';
     ES: 'Tamaño de la selección'; PT: 'Tamanho da seleção'; AF: 'Seleksiegrootte'),
    (EN: 'Selection: %d x %d'; PL: 'Zaznaczenie: %d x %d'; CS: 'Výběr: %d × %d';
     FR: 'Sélection : %d x %d'; DE: 'Auswahl: %d x %d'; IT: 'Selezione: %d x %d';
     ES: 'Selección: %d x %d'; PT: 'Seleção: %d x %d'; AF: 'Seleksie: %d x %d'),
    (EN: 'Map to OCS 32-colour palette with dithering'; PL: 'Mapowanie do palety OCS 32 kolorów'; CS: 'Mapovat na OCS 32barevnou paletu s ditheringem';
     FR: 'Convertir vers la palette OCS 32 couleurs avec tramage'; DE: 'Auf OCS-32-Farben-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza OCS a 32 colori con retinatura';
     ES: 'Convertir a la paleta OCS de 32 colores con difuminado'; PT: 'Converter para a paleta OCS de 32 cores com reticulação'; AF: 'Karteer na OCS 32-kleure-palet met dither'),
    (EN: 'Map to EHB 64-colour palette with dithering'; PL: 'Mapowanie do palety EHB 64 kolorów (OCS + Half-Brite)'; CS: 'Mapovat na EHB 64barevnou paletu s ditheringem';
     FR: 'Convertir vers la palette EHB 64 couleurs avec tramage'; DE: 'Auf EHB-64-Farben-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza EHB a 64 colori con retinatura';
     ES: 'Convertir a la paleta EHB de 64 colores con difuminado'; PT: 'Converter para a paleta EHB de 64 cores com reticulação'; AF: 'Karteer na EHB 64-kleure-palet met dither'),
    (EN: 'Map to AGA 256-colour palette with dithering'; PL: 'Mapowanie do palety AGA 256 kolorów'; CS: 'Mapovat na AGA 256barevnou paletu s ditheringem';
     FR: 'Convertir vers la palette AGA 256 couleurs avec tramage'; DE: 'Auf AGA-256-Farben-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza AGA a 256 colori con retinatura';
     ES: 'Convertir a la paleta AGA de 256 colores con difuminado'; PT: 'Converter para a paleta AGA de 256 cores com reticulação'; AF: 'Karteer na AGA 256-kleure-palet met dither'),
    (EN: 'Map to Workbench 256-colour palette with dithering'; PL: 'Mapowanie do palety Workbench 256 kolorów'; CS: 'Mapovat na Workbench 256barevnou paletu s ditheringem';
     FR: 'Convertir vers la palette Workbench 256 couleurs avec tramage'; DE: 'Auf Workbench-256-Farben-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza Workbench a 256 colori con retinatura';
     ES: 'Convertir a la paleta Workbench de 256 colores con difuminado'; PT: 'Converter para a paleta Workbench de 256 cores com reticulação'; AF: 'Karteer na Workbench 256-kleure-palet met dither'),
    (EN: 'Map to MagicWB 8-colour palette with dithering'; PL: 'Mapowanie do palety MagicWB 8 kolorów'; CS: 'Mapovat na MagicWB 8barevnou paletu s ditheringem';
     FR: 'Convertir vers la palette MagicWB 8 couleurs avec tramage'; DE: 'Auf MagicWB-8-Farben-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza MagicWB a 8 colori con retinatura';
     ES: 'Convertir a la paleta MagicWB de 8 colores con difuminado'; PT: 'Converter para a paleta MagicWB de 8 cores com reticulação'; AF: 'Karteer na MagicWB 8-kleure-palet met dither'),
    (EN: 'Hue top (0-360):'; PL: 'Odcień górny (0–360):'; CS: 'Horní odstín (0-360):';
     FR: 'Teinte supérieure (0-360) :'; DE: 'Farbton oben (0-360):'; IT: 'Tonalità superiore (0-360):';
     ES: 'Tono superior (0-360):'; PT: 'Tonalidade superior (0-360):'; AF: 'Tint bo (0-360):'),
    (EN: 'Hue bottom (0-360):'; PL: 'Odcień dolny (0–360):'; CS: 'Dolní odstín (0-360):';
     FR: 'Teinte inférieure (0-360) :'; DE: 'Farbton unten (0-360):'; IT: 'Tonalità inferiore (0-360):';
     ES: 'Tono inferior (0-360):'; PT: 'Tonalidade inferior (0-360):'; AF: 'Tint onder (0-360):'),
    (EN: 'Number of bands (32-256):'; PL: 'Liczba pasów (32–256):'; CS: 'Počet pásem (32-256):';
     FR: 'Nombre de bandes (32-256) :'; DE: 'Anzahl der Bänder (32-256):'; IT: 'Numero di bande (32-256):';
     ES: 'Número de bandas (32-256):'; PT: 'Número de bandas (32-256):'; AF: 'Aantal bande (32-256):'),
    (EN: 'E-6 in C-41'; PL: 'E-6 w C-41'; CS: 'E-6 v C-41';
     FR: 'E-6 dans C-41'; DE: 'E-6 in C-41'; IT: 'E-6 in C-41';
     ES: 'E-6 en C-41'; PT: 'E-6 em C-41'; AF: 'E-6 in C-41'),
    (EN: 'C-41 in E-6'; PL: 'C-41 w E-6'; CS: 'C-41 v E-6';
     FR: 'C-41 dans E-6'; DE: 'C-41 in E-6'; IT: 'C-41 in E-6';
     ES: 'C-41 en E-6'; PT: 'C-41 em E-6'; AF: 'C-41 in E-6'),
    (EN: 'Kodak in Fuji developer'; PL: 'Kodak w wywoływaczu Fuji'; CS: 'Kodak ve vývojce Fuji';
     FR: 'Kodak dans révélateur Fuji'; DE: 'Kodak in Fuji-Entwickler'; IT: 'Kodak in sviluppo Fuji';
     ES: 'Kodak en revelador Fuji'; PT: 'Kodak em revelação Fuji'; AF: 'Kodak in Fuji-ontwikkelaar'),
    (EN: 'Fuji in Kodak developer'; PL: 'Fuji w wywoływaczu Kodak'; CS: 'Fuji ve vývojce Kodak';
     FR: 'Fuji dans révélateur Kodak'; DE: 'Fuji in Kodak-Entwickler'; IT: 'Fuji in sviluppo Kodak';
     ES: 'Fuji en revelador Kodak'; PT: 'Fuji em revelação Kodak'; AF: 'Fuji in Kodak-ontwikkelaar'),
    (EN: 'ECN-2 in C-41'; PL: 'ECN-2 w C-41'; CS: 'ECN-2 v C-41';
     FR: 'ECN-2 dans C-41'; DE: 'ECN-2 in C-41'; IT: 'ECN-2 in C-41';
     ES: 'ECN-2 en C-41'; PT: 'ECN-2 em C-41'; AF: 'ECN-2 in C-41'),
    (EN: 'Font size (status bar):'; PL: 'Rozmiar czcionki (pasek statusu):'; CS: 'Velikost písma (stavový řádek):';
     FR: 'Taille de la police (barre d’état) :'; DE: 'Schriftgröße (Statusleiste):'; IT: 'Dimensione carattere (barra di stato):';
     ES: 'Tamaño de fuente (barra de estado):'; PT: 'Tamanho do tipo de letra (barra de estado):'; AF: 'Fontgrootte (statusbalk):'),
    (EN: 'Classic AmigaOS (4 colours)'; PL: 'AmigaOS klasyczny (4 kolory)'; CS: 'Klasický AmigaOS (4 barvy)';
     FR: 'AmigaOS classique (4 couleurs)'; DE: 'Klassisches AmigaOS (4 Farben)'; IT: 'AmigaOS classico (4 colori)';
     ES: 'AmigaOS clásico (4 colores)'; PT: 'AmigaOS clássico (4 cores)'; AF: 'Klassieke AmigaOS (4 kleure)'),
    (EN: 'Tiling...'; PL: 'Kafelkowanie...'; CS: 'Dlaždice...';
     FR: 'Mosaïque…'; DE: 'Kacheln...'; IT: 'Affiancamento...';
     ES: 'Mosaico...'; PT: 'Mosaico...'; AF: 'Teëling...'),
    (EN: 'Tile image to fill target dimensions'; PL: 'Powiela obraz jako kafelki do wypełnienia obszaru'; CS: 'Rozložit obrázek na dlaždice pro vyplnění cílových rozměrů';
     FR: 'Répéter l’image en mosaïque pour remplir les dimensions cibles'; DE: 'Bild kacheln, um Zielgröße zu füllen'; IT: 'Ripeti l''immagine per riempire le dimensioni di destinazione';
     ES: 'Repetir la imagen en mosaico para rellenar las dimensiones de destino'; PT: 'Repetir a imagem para preencher as dimensões de destino'; AF: 'Teël beeld om teikendimensies te vul'),
    (EN: 'Amiga Background...'; PL: 'Tło Amiga...'; CS: 'Amiga pozadí...';
     FR: 'Arrière-plan Amiga…'; DE: 'Amiga-Hintergrund...'; IT: 'Sfondo Amiga...';
     ES: 'Fondo Amiga...'; PT: 'Fundo Amiga...'; AF: 'Amiga-agtergrond...'),
    (EN: 'Target resolution:'; PL: 'Rozdzielczość docelowa:'; CS: 'Cílové rozlišení:';
     FR: 'Résolution cible :'; DE: 'Zielauflösung:'; IT: 'Risoluzione di destinazione:';
     ES: 'Resolución de destino:'; PT: 'Resolução de destino:'; AF: 'Teikenresolusie:'),
    (EN: 'Image alignment:'; PL: 'Wyrównanie obrazu:'; CS: 'Zarovnání obrázku:';
     FR: 'Alignement de l’image :'; DE: 'Bildausrichtung:'; IT: 'Allineamento immagine:';
     ES: 'Alineación de la imagen:'; PT: 'Alinhamento da imagem:'; AF: 'Beeldbelyning:'),
    (EN: 'Background colour (MagicWB palette):'; PL: 'Kolor tła (paleta MagicWB):'; CS: 'Barva pozadí (paleta MagicWB):';
     FR: 'Couleur d’arrière-plan (palette MagicWB) :'; DE: 'Hintergrundfarbe (MagicWB-Palette):'; IT: 'Colore di sfondo (tavolozza MagicWB):';
     ES: 'Color de fondo (paleta MagicWB):'; PT: 'Cor de fundo (paleta MagicWB):'; AF: 'Agtergrondkleur (MagicWB-palet):'),
    (EN: 'Grey'; PL: 'Szary'; CS: 'Šedá';
     FR: 'Gris'; DE: 'Grau'; IT: 'Grigio';
     ES: 'Gris'; PT: 'Cinzento'; AF: 'Grys'),
    (EN: 'Black'; PL: 'Czarny'; CS: 'Černá';
     FR: 'Noir'; DE: 'Schwarz'; IT: 'Nero';
     ES: 'Negro'; PT: 'Preto'; AF: 'Swart'),
    (EN: 'White'; PL: 'Biały'; CS: 'Bílá';
     FR: 'Blanc'; DE: 'Weiß'; IT: 'Bianco';
     ES: 'Blanco'; PT: 'Branco'; AF: 'Wit'),
    (EN: 'Blue'; PL: 'Niebieski'; CS: 'Modrá';
     FR: 'Bleu'; DE: 'Blau'; IT: 'Blu';
     ES: 'Azul'; PT: 'Azul'; AF: 'Blou'),
    (EN: 'Dark grey'; PL: 'Ciemny szary'; CS: 'Tmavě šedá';
     FR: 'Gris foncé'; DE: 'Dunkelgrau'; IT: 'Grigio scuro';
     ES: 'Gris oscuro'; PT: 'Cinzento escuro'; AF: 'Donkergrys'),
    (EN: 'Light grey'; PL: 'Jasny szary'; CS: 'Světle šedá';
     FR: 'Gris clair'; DE: 'Hellgrau'; IT: 'Grigio chiaro';
     ES: 'Gris claro'; PT: 'Cinzento claro'; AF: 'Liggrys'),
    (EN: 'Brown'; PL: 'Brązowy'; CS: 'Hnědá';
     FR: 'Marron'; DE: 'Braun'; IT: 'Marrone';
     ES: 'Marrón'; PT: 'Castanho'; AF: 'Bruin'),
    (EN: 'Salmon'; PL: 'Łososiowy'; CS: 'Lososová';
     FR: 'Saumon'; DE: 'Lachs'; IT: 'Salmone';
     ES: 'Salmón'; PT: 'Salmão'; AF: 'Salm'),
    (EN: 'Amiga Background (stretched, MagicWB)...'; PL: 'Tło Amiga (rozciągnięte, MagicWB)...'; CS: 'Amiga pozadí (roztažené, MagicWB)...';
     FR: 'Arrière-plan Amiga (étiré, MagicWB)…'; DE: 'Amiga-Hintergrund (gestreckt, MagicWB)...'; IT: 'Sfondo Amiga (stirato, MagicWB)...';
     ES: 'Fondo Amiga (estirado, MagicWB)...'; PT: 'Fundo Amiga (esticado, MagicWB)...'; AF: 'Amiga-agtergrond (uitgerek, MagicWB)...'),
    (EN: 'Scale image to Amiga resolution with stretched edge fill'; PL: 'Skaluje obraz do rozdzielczości Amigi z rozciąganiem krawędzi'; CS: 'Přizpůsobit obrázek amigovskému rozlišení s roztažením okrajů';
     FR: 'Adapter l’image à la résolution Amiga avec remplissage des bords étiré'; DE: 'Bild auf Amiga-Auflösung mit gestrecktem Rand skalieren'; IT: 'Adatta l''immagine alla risoluzione Amiga con riempimento dei bordi esteso';
     ES: 'Escalar la imagen a la resolución Amiga con relleno de bordes estirado'; PT: 'Ajustar a imagem à resolução Amiga com preenchimento das margens esticado'; AF: 'Skaal beeld na Amiga-resolusie met uitgerekte randvulling'),
    (EN: 'Custom colour...'; PL: 'Inny kolor...'; CS: 'Vlastní barva...';
     FR: 'Couleur personnalisée…'; DE: 'Benutzerdefinierte Farbe...'; IT: 'Colore personalizzato...';
     ES: 'Color personalizado...'; PT: 'Cor personalizada...'; AF: 'Aangepaste kleur...'),
    (EN: 'Export...'; PL: 'Eksportuj...'; CS: 'Exportovat...';
     FR: 'Exporter…'; DE: 'Exportieren...'; IT: 'Esporta...';
     ES: 'Exportar...'; PT: 'Exportar...'; AF: 'Voer uit...'),
    (EN: 'Import...'; PL: 'Importuj...'; CS: 'Importovat...';
     FR: 'Importer…'; DE: 'Importieren...'; IT: 'Importa...';
     ES: 'Importar...'; PT: 'Importar...'; AF: 'Voer in...'),
    (EN: 'Export macro'; PL: 'Eksportuj makro'; CS: 'Exportovat makro';
     FR: 'Exporter la macro'; DE: 'Makro exportieren'; IT: 'Esporta macro';
     ES: 'Exportar macro'; PT: 'Exportar macro'; AF: 'Voer makro uit'),
    (EN: 'Macro exported successfully.'; PL: 'Makro zostało pomyślnie wyeksportowane.'; CS: 'Makro úspěšně exportováno.';
     FR: 'Macro exportée avec succès.'; DE: 'Makro erfolgreich exportiert.'; IT: 'Macro esportata con successo.';
     ES: 'Macro exportada correctamente.'; PT: 'Macro exportada com sucesso.'; AF: 'Makro suksesvol uitgevoer.'),
    (EN: 'Import macro'; PL: 'Importuj makro'; CS: 'Importovat makro';
     FR: 'Importer une macro'; DE: 'Makro importieren'; IT: 'Importa macro';
     ES: 'Importar macro'; PT: 'Importar macro'; AF: 'Voer makro in'),
    (EN: 'Invalid macro file.'; PL: 'Nieprawidłowy plik makra.'; CS: 'Neplatný soubor makra.';
     FR: 'Fichier de macro invalide.'; DE: 'Ungültige Makrodatei.'; IT: 'File macro non valido.';
     ES: 'Archivo de macro no válido.'; PT: 'Ficheiro de macro inválido.'; AF: 'Ongeldige makrolêer.'),
    (EN: 'A macro with this name already exists. Overwrite?'; PL: 'Makro o tej nazwie już istnieje. Nadpisać?'; CS: 'Makro s tímto názvem již existuje. Přepsat?';
     FR: 'Une macro portant ce nom existe déjà. La remplacer ?'; DE: 'Ein Makro mit diesem Namen existiert bereits. Überschreiben?'; IT: 'Esiste già una macro con questo nome. Sovrascriverla?';
     ES: 'Ya existe una macro con este nombre. ¿Desea reemplazarla?'; PT: 'Já existe uma macro com este nome. Substituí-la?'; AF: '''n Makro met hierdie naam bestaan reeds. Oorskryf?'),
    (EN: 'Macro imported successfully.'; PL: 'Makro zostało pomyślnie zaimportowane.'; CS: 'Makro úspěšně importováno.';
     FR: 'Macro importée avec succès.'; DE: 'Makro erfolgreich importiert.'; IT: 'Macro importata con successo.';
     ES: 'Macro importada correctamente.'; PT: 'Macro importada com sucesso.'; AF: 'Makro suksesvol ingevoer.'),
    (EN: 'Remember window size and position'; PL: 'Zapamiętuj rozmiar i położenie okna'; CS: 'Zapamatovat velikost a pozici okna';
     FR: 'Mémoriser la taille et la position de la fenêtre'; DE: 'Fenstergröße und -position merken'; IT: 'Ricorda dimensione e posizione della finestra';
     ES: 'Recordar el tamaño y la posición de la ventana'; PT: 'Memorizar o tamanho e a posição da janela'; AF: 'Onthou venstergrootte en posisie'),
    (EN: 'Number of recent files:'; PL: 'Liczba ostatnich plików:'; CS: 'Počet nedávných souborů:';
     FR: 'Nombre de fichiers récents :'; DE: 'Anzahl der zuletzt verwendeten Dateien:'; IT: 'Numero di file recenti:';
     ES: 'Número de archivos recientes:'; PT: 'Número de ficheiros recentes:'; AF: 'Aantal onlangse lêers:'),
    (EN: 'Exit without saving changes'; PL: 'Wyjście bez zapisanych zmian'; CS: 'Ukončit bez uložení změn';
     FR: 'Quitter sans enregistrer les modifications'; DE: 'Beenden ohne Änderungen zu speichern'; IT: 'Esci senza salvare le modifiche';
     ES: 'Salir sin guardar los cambios'; PT: 'Sair sem guardar as alterações'; AF: 'Sluit sonder om veranderinge te stoor'),
    (EN: 'Relief...'; PL: 'Płaskorzeźba...'; CS: 'Basreliéf...';
     FR: 'Relief…'; DE: 'Relief...'; IT: 'Bassorilievo...';
     ES: 'Bajo relieve...'; PT: 'Baixo-relevo...'; AF: 'Bas-reliëf...'),
    (EN: 'Material bas-relief from image luminance'; PL: 'Płaskorzeźba materiałowa z jasności obrazu'; CS: 'Materiálový basreliéf z jasu obrázku';
     FR: 'Relief de matériau à partir de la luminance de l’image'; DE: 'Materialrelief aus Bildluminanz'; IT: 'Rilievo del materiale dalla luminanza dell''immagine';
     ES: 'Relieve del material a partir de la luminancia de la imagen'; PT: 'Relevo do material a partir da luminância da imagem'; AF: 'Materiaal-basreliëf van beeldluminessensie'),
    (EN: 'Depth (1-100):'; PL: 'Głębokość (1–100):'; CS: 'Hloubka (1-100):';
     FR: 'Profondeur (1-100) :'; DE: 'Tiefe (1-100):'; IT: 'Profondità (1-100):';
     ES: 'Profundidad (1-100):'; PT: 'Profundidade (1-100):'; AF: 'Diepte (1-100):'),
    (EN: 'Plaster / white stone'; PL: 'Gips / biały kamień'; CS: 'Sádra / bílý kámen';
     FR: 'Plâtre / pierre blanche'; DE: 'Gips / weißer Stein'; IT: 'Gesso / pietra bianca';
     ES: 'Yeso / piedra blanca'; PT: 'Gesso / pedra branca'; AF: 'Pleister / wit klip'),
    (EN: 'White marble'; PL: 'Biały marmur'; CS: 'Bílý mramor';
     FR: 'Marbre blanc'; DE: 'Weißer Marmor'; IT: 'Marmo bianco';
     ES: 'Mármol blanco'; PT: 'Mármore branco'; AF: 'Wit marmer'),
    (EN: 'Grey stone'; PL: 'Szary kamień'; CS: 'Šedý kámen';
     FR: 'Pierre grise'; DE: 'Grauer Stein'; IT: 'Pietra grigia';
     ES: 'Piedra gris'; PT: 'Pedra cinzenta'; AF: 'Grys klip'),
    (EN: 'Bronze / medal'; PL: 'Brąz / medal'; CS: 'Bronz / medaile';
     FR: 'Bronze / médaille'; DE: 'Bronze / Medaille'; IT: 'Bronzo / medaglia';
     ES: 'Bronce / medalla'; PT: 'Bronze / medalha'; AF: 'Brons / medalje'),
    (EN: 'Sandstone'; PL: 'Piaskowiec'; CS: 'Pískovec';
     FR: 'Grès'; DE: 'Sandstein'; IT: 'Arenaria';
     ES: 'Arenisca'; PT: 'Arenito'; AF: 'Sandklip'),
    (EN: 'Scale (%):'; PL: 'Skala (%):'; CS: 'Měřítko (%):';
     FR: 'Échelle (%) :'; DE: 'Maßstab (%):'; IT: 'Scala (%):';
     ES: 'Escala (%):'; PT: 'Escala (%):'; AF: 'Skaal (%):'),
    (EN: 'Keep aspect ratio'; PL: 'Zachowaj proporcje'; CS: 'Zachovat poměr stran';
     FR: 'Conserver les proportions'; DE: 'Seitenverhältnis beibehalten'; IT: 'Mantieni proporzioni';
     ES: 'Mantener la relación de aspecto'; PT: 'Manter a proporção'; AF: 'Hou aspekverhouding'),
    (EN: 'Emergo...'; PL: 'Emergo...'; CS: 'Emergo...';
     FR: 'Emergo…'; DE: 'Emergo...'; IT: 'Emergo...';
     ES: 'Emergo...'; PT: 'Emergo...'; AF: 'Emergo...'),
    (EN: 'Français (French)'; PL: 'Français (francuski)'; CS: 'Français (Francouzština)';
     FR: 'Français'; DE: 'Français (Französisch)'; IT: 'Français (Francese)';
     ES: 'Français (Francés)'; PT: 'Français (Francês)'; AF: 'Français (Frans)'),
    (EN: 'Español (Spanish)'; PL: 'Español (hiszpański)'; CS: 'Español (Španělština)';
     FR: 'Español (Espagnol)'; DE: 'Español (Spanisch)'; IT: 'Español (Spagnolo)';
     ES: 'Español'; PT: 'Español (Espanhol)'; AF: 'Español (Spaans)'),
    (EN: 'Italiano (Italian)'; PL: 'Italiano (włoski)'; CS: 'Italiano (Italština)';
     FR: 'Italiano (Italien)'; DE: 'Italiano (Italienisch)'; IT: 'Italiano';
     ES: 'Italiano'; PT: 'Italiano'; AF: 'Italiano (Italiaans)'),
    (EN: 'Deutsch (German)'; PL: 'Deutsch (niemiecki)'; CS: 'Deutsch (Němčina)';
     FR: 'Deutsch (Allemand)'; DE: 'Deutsch'; IT: 'Deutsch (Tedesco)';
     ES: 'Deutsch (Alemán)'; PT: 'Deutsch (Alemão)'; AF: 'Deutsch (Duits)'),
    (EN: 'Edit macro'; PL: 'Edytuj makro'; CS: 'Upravit makro';
     FR: 'Modifier la macro'; DE: 'Makro bearbeiten'; IT: 'Modifica macro';
     ES: 'Editar macro'; PT: 'Editar macro'; AF: 'Wysig makro'),
    (EN: 'Remove step'; PL: 'Usuń krok'; CS: 'Odebrat krok';
     FR: 'Supprimer l’étape'; DE: 'Schritt entfernen'; IT: 'Rimuovi passaggio';
     ES: 'Eliminar paso'; PT: 'Remover passo'; AF: 'Verwyder stap'),
    (EN: 'Manual'; PL: 'Ręcznie'; CS: 'Ruční';
     FR: 'Manuel'; DE: 'Manuell'; IT: 'Manuale';
     ES: 'Manual'; PT: 'Manual'; AF: 'Handmatig'),
    (EN: 'Automatic'; PL: 'Automatycznie'; CS: 'Automatické';
     FR: 'Automatique'; DE: 'Automatisch'; IT: 'Automatico';
     ES: 'Automático'; PT: 'Automático'; AF: 'Outomaties'),
    (EN: 'Operation completed.'; PL: 'Operacja zakończona.'; CS: 'Operace dokončena.';
     FR: 'Opération terminée.'; DE: 'Vorgang abgeschlossen.'; IT: 'Operazione completata.';
     ES: 'Operación completada.'; PT: 'Operação concluída.'; AF: 'Bewerking voltooi.'),
    (EN: 'The result is ready.'; PL: 'Wynik jest gotowy.'; CS: 'Výsledek je připraven.';
     FR: 'Le résultat est prêt.'; DE: 'Das Ergebnis ist bereit.'; IT: 'Il risultato è pronto.';
     ES: 'El resultado está listo.'; PT: 'O resultado está pronto.'; AF: 'Die resultaat is gereed.'),
    (EN: 'You can return to your computer.'; PL: 'Możesz wrócić do komputera.'; CS: 'Můžete se vrátit k počítači.';
     FR: 'Vous pouvez retourner à votre ordinateur.'; DE: 'Sie können zu Ihrem Computer zurückkehren.'; IT: 'Puoi tornare al computer.';
     ES: 'Puede volver a su ordenador.'; PT: 'Pode voltar ao computador.'; AF: 'U kan na u rekenaar terugkeer.'),
    (EN: 'Your coffee has probably gone cold.'; PL: 'Kawa pewnie już wystygła.'; CS: 'Vaše káva pravděpodobně vychladla.';
     FR: 'Votre café a probablement refroidi.'; DE: 'Ihr Kaffee ist wahrscheinlich kalt geworden.'; IT: 'Probabilmente il tuo caffè si è raffreddato.';
     ES: 'Es probable que su café ya se haya enfriado.'; PT: 'Provavelmente o seu café já arrefeceu.'; AF: 'U koffie het waarskynlik koud geword.'),
    (EN: 'Congratulations. The CPU survived.'; PL: 'Gratulacje. Procesor przeżył.'; CS: 'Gratulujeme. CPU přežil.';
     FR: 'Félicitations. Le processeur a survécu.'; DE: 'Glückwunsch! Die CPU hat überlebt.'; IT: 'Congratulazioni. La CPU è sopravvissuta.';
     ES: 'Enhorabuena. La CPU ha sobrevivido.'; PT: 'Parabéns. O CPU sobreviveu.'; AF: 'Geluk. Die SVE het oorleef.'),
    (EN: 'I thought this would never end.'; PL: 'Myślałem, że to się już nigdy nie skończy.'; CS: 'Myslel jsem, že to nikdy neskončí.';
     FR: 'Je pensais que cela ne finirait jamais.'; DE: 'Ich dachte, das würde nie enden.'; IT: 'Pensavo che non sarebbe mai finita.';
     ES: 'Pensé que esto nunca terminaría.'; PT: 'Pensei que isto nunca mais acabava.'; AF: 'Ek het gedink dit sou nooit eindig nie.'),
    (EN: 'Hallelujah! At last.'; PL: 'Alleluja! Nareszcie.'; CS: 'Haleluja! Konečně.';
     FR: 'Alléluia ! Enfin.'; DE: 'Halleluja! Endlich.'; IT: 'Alleluia! Finalmente.';
     ES: '¡Aleluya! Por fin.'; PT: 'Aleluia! Finalmente.'; AF: 'Halleluja! Uiteindelik.'),
    (EN: 'It worked. Everything is ready.'; PL: 'Udało się. Wszystko gotowe.'; CS: 'Fungovalo to. Vše je připraveno.';
     FR: 'Ça a fonctionné. Tout est prêt.'; DE: 'Es hat funktioniert. Alles ist bereit.'; IT: 'Ha funzionato. È tutto pronto.';
     ES: 'Ha funcionado. Todo está listo.'; PT: 'Funcionou. Está tudo pronto.'; AF: 'Dit het gewerk. Alles is gereed.'),
    (EN: 'End of waiting.'; PL: 'Koniec oczekiwania.'; CS: 'Konec čekání.';
     FR: 'Fin de l’attente.'; DE: 'Warten beendet.'; IT: 'Fine dell''attesa.';
     ES: 'Fin de la espera.'; PT: 'Fim da espera.'; AF: 'Einde van wag.'),
    (EN: 'Thank you for your patience.'; PL: 'Dziękujemy za cierpliwość.'; CS: 'Děkujeme za trpělivost.';
     FR: 'Merci pour votre patience.'; DE: 'Vielen Dank für Ihre Geduld.'; IT: 'Grazie per la pazienza.';
     ES: 'Gracias por su paciencia.'; PT: 'Obrigado pela sua paciência.'; AF: 'Dankie vir u geduld.'),
    (EN: 'Emergo — intelligent shadow detail recovery'; PL: 'Emergo — inteligentne wydobycie szczegółów z cieni'; CS: 'Emergo — inteligentní obnova detailů stínů';
     FR: 'Emergo — récupération intelligente des détails dans les ombres'; DE: 'Emergo — intelligente Schattenaufhellung'; IT: 'Emergo — recupero intelligente dei dettagli nelle ombre';
     ES: 'Emergo — recuperación inteligente de detalles en las sombras'; PT: 'Emergo — recuperação inteligente dos detalhes nas sombras'; AF: 'Emergo — intelligente herstel van skadubesonderhede'),
    (EN: 'Preview 100%'; PL: 'Podgląd 100%'; CS: 'Náhled 100%';
     FR: 'Aperçu 100 %'; DE: 'Vorschau 100%'; IT: 'Anteprima 100%';
     ES: 'Vista previa al 100 %'; PT: 'Pré-visualização a 100%'; AF: 'Voorskou 100%'),
    (EN: 'HAM simulation'; PL: 'Symulacja HAM'; CS: 'Simulace HAM';
     FR: 'Simulation HAM'; DE: 'HAM-Simulation'; IT: 'Simulazione HAM';
     ES: 'Simulación HAM'; PT: 'Simulação HAM'; AF: 'HAM-simulasie'),
    (EN: 'This effect is extremely demanding.\nFor images above 2 MP processing may take several minutes.'; PL: 'Ten efekt jest wyjątkowo wymagający obliczeniowo.\nDla zdjęć powyżej 2 MP czas może wynieść kilka minut.'; CS: 'Tento efekt je extrémně náročný.\nU obrázků nad 2 MP může zpracování trvat několik minut.';
     FR: 'Cet effet est extrêmement exigeant.\nPour les images de plus de 2 MP, le traitement peut prendre plusieurs minutes.'; DE: 'Dieser Effekt ist extrem rechenintensiv.\nBei Bildern über 2 MP kann die Verarbeitung mehrere Minuten dauern.'; IT: 'Questo effetto richiede moltissime risorse.\nPer immagini superiori a 2 MP l''elaborazione può richiedere diversi minuti.';
     ES: 'Este efecto requiere muchísimos recursos.\nEn imágenes de más de 2 MP el procesamiento puede tardar varios minutos.'; PT: 'Este efeito exige muitos recursos.\nPara imagens com mais de 2 MP, o processamento pode demorar vários minutos.'; AF: 'Hierdie effek is uiters veeleisend.\nVir beelde groter as 2 MP kan verwerking etlike minute duur.'),
    (EN: 'Fake bokeh...'; PL: 'Sztuczne bokeh...'; CS: 'Falešný bokeh...';
     FR: 'Faux bokeh…'; DE: 'Künstliches Bokeh...'; IT: 'Falso bokeh...';
     ES: 'Bokeh falso...'; PT: 'Bokeh falso...'; AF: 'Vals bokeh...'),
    (EN: 'Tilt-shift (miniature)...'; PL: 'Makieta...'; CS: 'Tilt-shift (miniatura)...';
     FR: 'Tilt-shift (miniature)…'; DE: 'Tilt-Shift (Miniatur)...'; IT: 'Tilt-shift (miniatura)...';
     ES: 'Tilt-shift (miniatura)...'; PT: 'Tilt-shift (miniatura)...'; AF: 'Kantel-skuif (miniatuur)...'),
    (EN: 'Graduated blur'; PL: 'Stopniowane rozmycie'; CS: 'Plynulé rozmazání';
     FR: 'Flou progressif'; DE: 'Verlaufsweichzeichnung'; IT: 'Sfocatura graduata';
     ES: 'Desenfoque gradual'; PT: 'Desfocagem gradual'; AF: 'Gegradueerde vervaging'),
    (EN: 'Strength:'; PL: 'Siła:'; CS: 'Síla:';
     FR: 'Force :'; DE: 'Stärke:'; IT: 'Intensità:';
     ES: 'Intensidad:'; PT: 'Intensidade:'; AF: 'Sterkte:'),
    (EN: 'Shape:'; PL: 'Kształt:'; CS: 'Tvar:';
     FR: 'Forme :'; DE: 'Form:'; IT: 'Forma:';
     ES: 'Forma:'; PT: 'Forma:'; AF: 'Vorm:'),
    (EN: 'Radial (bokeh)'; PL: 'Radialny (bokeh)'; CS: 'Radiální (bokeh)';
     FR: 'Radial (bokeh)'; DE: 'Radial (Bokeh)'; IT: 'Radiale (bokeh)';
     ES: 'Radial (bokeh)'; PT: 'Radial (bokeh)'; AF: 'Radiaal (bokeh)'),
    (EN: 'Linear (tilt-shift)'; PL: 'Liniowy (tilt-shift)'; CS: 'Lineární (tilt-shift)';
     FR: 'Linéaire (tilt-shift)'; DE: 'Linear (Tilt-Shift)'; IT: 'Lineare (tilt-shift)';
     ES: 'Lineal (tilt-shift)'; PT: 'Linear (tilt-shift)'; AF: 'Lineêr (kantel-skuif)'),
    (EN: 'CMYK misregistration...'; PL: 'Błąd CMYK...'; CS: 'CMYK neregistrace...';
     FR: 'Décalage CMJN…'; DE: 'CMYK-Fehlregistrierung...'; IT: 'Disallineamento CMYK...';
     ES: 'Desalineación CMYK...'; PT: 'Desalinhamento CMYK...'; AF: 'CMYK-misregistrasie...'),
    (EN: 'CMYK misregistration'; PL: 'Błąd CMYK'; CS: 'CMYK neregistrace';
     FR: 'Décalage CMJN'; DE: 'CMYK-Fehlregistrierung'; IT: 'Disallineamento CMYK';
     ES: 'Desalineación CMYK'; PT: 'Desalinhamento CMYK'; AF: 'CMYK-misregistrasie'),
    (EN: 'Shift strength:'; PL: 'Siła przesunięcia:'; CS: 'Síla posunu:';
     FR: 'Intensité du décalage :'; DE: 'Versatz:'; IT: 'Intensità dello spostamento:';
     ES: 'Intensidad del desplazamiento:'; PT: 'Intensidade do desvio:'; AF: 'Verskuiwingssterkte:'),
    (EN: 'Tritone...'; PL: 'Trójkolor...'; CS: 'Tritón...';
     FR: 'Triton…'; DE: 'Triton...'; IT: 'Tritono...';
     ES: 'Tritono...'; PT: 'Tritom...'; AF: 'Driekleur...'),
    (EN: 'Tritone'; PL: 'Trójkolor'; CS: 'Tritón';
     FR: 'Triton'; DE: 'Triton'; IT: 'Tritono';
     ES: 'Tritono'; PT: 'Tritom'; AF: 'Driekleur'),
    (EN: 'Quad-tone...'; PL: 'Czterokolor...'; CS: 'Kvadrón...';
     FR: 'Quadrichromie tonale…'; DE: 'Quad-Ton...'; IT: 'Quadritono...';
     ES: 'Cuadritono...'; PT: 'Quadritom...'; AF: 'Vierkleur...'),
    (EN: 'Quad-tone'; PL: 'Czterokolor'; CS: 'Kvadrón';
     FR: 'Quadrichromie tonale'; DE: 'Quad-Ton'; IT: 'Quadritono';
     ES: 'Cuadritono'; PT: 'Quadritom'; AF: 'Vierkleur'),
    (EN: 'Colour 1 (shadows)'; PL: 'Kolor 1 (cienie)'; CS: 'Barva 1 (stíny)';
     FR: 'Couleur 1 (ombres)'; DE: 'Farbe 1 (Schatten)'; IT: 'Colore 1 (ombre)';
     ES: 'Color 1 (sombras)'; PT: 'Cor 1 (sombras)'; AF: 'Kleur 1 (skaduwees)'),
    (EN: 'Colour 2 (midtones)'; PL: 'Kolor 2 (półtony)'; CS: 'Barva 2 (střední tóny)';
     FR: 'Couleur 2 (tons moyens)'; DE: 'Farbe 2 (Mitteltöne)'; IT: 'Colore 2 (toni medi)';
     ES: 'Color 2 (tonos medios)'; PT: 'Cor 2 (tons médios)'; AF: 'Kleur 2 (middeltone)'),
    (EN: 'Colour 3 (highlights)'; PL: 'Kolor 3 (światła)'; CS: 'Barva 3 (světla)';
     FR: 'Couleur 3 (hautes lumières)'; DE: 'Farbe 3 (Lichter)'; IT: 'Colore 3 (alte luci)';
     ES: 'Color 3 (altas luces)'; PT: 'Cor 3 (altas luzes)'; AF: 'Kleur 3 (hoogtepunte)'),
    (EN: 'Colour 4 (extreme highlights)'; PL: 'Kolor 4 (ekstremalne światła)'; CS: 'Barva 4 (extrémní světla)';
     FR: 'Couleur 4 (hautes lumières extrêmes)'; DE: 'Farbe 4 (Spitzlichter)'; IT: 'Colore 4 (luci estreme)';
     ES: 'Color 4 (luces extremas)'; PT: 'Cor 4 (luzes extremas)'; AF: 'Kleur 4 (uiterste hoogtepunte)'),
    (EN: 'Chromatic aberration...'; PL: 'Aberracja chromatyczna...'; CS: 'Chromatická aberace...';
     FR: 'Aberration chromatique…'; DE: 'Chromatische Aberration...'; IT: 'Aberrazione cromatica...';
     ES: 'Aberración cromática...'; PT: 'Aberração cromática...'; AF: 'Chromatiese aberrasie...'),
    (EN: 'Chromatic aberration'; PL: 'Aberracja chromatyczna'; CS: 'Chromatická aberace';
     FR: 'Aberration chromatique'; DE: 'Chromatische Aberration'; IT: 'Aberrazione cromatica';
     ES: 'Aberración cromática'; PT: 'Aberração cromática'; AF: 'Chromatiese aberrasie'),
    (EN: 'Shift:'; PL: 'Przesunięcie'; CS: 'Posun:';
     FR: 'Décalage :'; DE: 'Versatz:'; IT: 'Spostamento:';
     ES: 'Desplazamiento:'; PT: 'Desvio:'; AF: 'Verskuiwing:'),
    (EN: 'Centrum X:'; PL: 'Centrum X:'; CS: 'Střed X:';
     FR: 'Centre X :'; DE: 'Mitte X:'; IT: 'Centro X:';
     ES: 'Centro X:'; PT: 'Centro X:'; AF: 'Sentrum X:'),
    (EN: 'Centrum Y:'; PL: 'Centrum Y:'; CS: 'Střed Y:';
     FR: 'Centre Y :'; DE: 'Mitte Y:'; IT: 'Centro Y:';
     ES: 'Centro Y:'; PT: 'Centro Y:'; AF: 'Sentrum Y:'),
    (EN: 'Radius:'; PL: 'Promień:'; CS: 'Poloměr:';
     FR: 'Rayon :'; DE: 'Radius:'; IT: 'Raggio:';
     ES: 'Radio:'; PT: 'Raio:'; AF: 'Radius:'),
    (EN: 'Falloff:'; PL: 'Zanik:'; CS: 'Útlum:';
     FR: 'Atténuation :'; DE: 'Abfall:'; IT: 'Attenuazione:';
     ES: 'Atenuación:'; PT: 'Atenuação:'; AF: 'Verval:'),
    (EN: 'Band position:'; PL: 'Pozycja pasa:'; CS: 'Pozice pásma:';
     FR: 'Position de la bande :'; DE: 'Bandposition:'; IT: 'Posizione della banda:';
     ES: 'Posición de la banda:'; PT: 'Posição da faixa:'; AF: 'Bandposisie:'),
    (EN: 'Band height:'; PL: 'Wysokość pasa:'; CS: 'Výška pásma:';
     FR: 'Hauteur de la bande :'; DE: 'Bandhöhe:'; IT: 'Altezza della banda:';
     ES: 'Altura de la banda:'; PT: 'Altura da faixa:'; AF: 'Bandhoogte:'),
    (EN: 'Other retro computers'; PL: 'Inne retrokomputery'; CS: 'Ostatní retro počítače';
     FR: 'Autres ordinateurs rétro'; DE: 'Andere Retro-Systeme'; IT: 'Altri computer retro';
     ES: 'Otros ordenadores retro'; PT: 'Outros computadores retro'; AF: 'Ander retro-rekenaars'),
    (EN: 'C64 — Pepto / Colodore...'; PL: 'C64 — Pepto / Colodore...'; CS: 'C64 — Pepto / Colodore...';
     FR: 'C64 — Pepto / Colodore…'; DE: 'Commodore 64 — Pepto / Colodore...'; IT: 'C64 — Pepto / Colodore...';
     ES: 'C64 — Pepto / Colodore...'; PT: 'C64 — Pepto / Colodore...'; AF: 'C64 — Pepto / Colodore...'),
    (EN: 'Commodore 64 palette — Pepto or Colodore'; PL: 'Paleta Commodore 64 — Pepto lub Colodore'; CS: 'Paleta Commodore 64 — Pepto nebo Colodore';
     FR: 'Palette Commodore 64 — Pepto ou Colodore'; DE: 'Commodore-64-Palette — Pepto oder Colodore'; IT: 'Tavolozza Commodore 64 — Pepto o Colodore';
     ES: 'Paleta Commodore 64 — Pepto o Colodore'; PT: 'Paleta Commodore 64 — Pepto ou Colodore'; AF: 'Commodore 64-palet — Pepto of Colodore'),
    (EN: 'Commodore 64'; PL: 'Commodore 64'; CS: 'Commodore 64';
     FR: 'Commodore 64'; DE: 'Commodore 64'; IT: 'Commodore 64';
     ES: 'Commodore 64'; PT: 'Commodore 64'; AF: 'Commodore 64'),
    (EN: 'Map to Commodore 64 palette with dithering'; PL: 'Mapowanie do palety Commodore 64 z roztrząsaniem'; CS: 'Mapovat na paletu Commodore 64 s ditheringem';
     FR: 'Convertir vers la palette Commodore 64 avec tramage'; DE: 'Auf Commodore-64-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza Commodore 64 con retinatura';
     ES: 'Convertir a la paleta Commodore 64 con difuminado'; PT: 'Converter para a paleta Commodore 64 com reticulação'; AF: 'Karteer na Commodore 64-palet met dither'),
    (EN: 'Pepto'; PL: 'Pepto'; CS: 'Pepto';
     FR: 'Pepto'; DE: 'Pepto'; IT: 'Pepto';
     ES: 'Pepto'; PT: 'Pepto'; AF: 'Pepto'),
    (EN: 'Colodore'; PL: 'Colodore'; CS: 'Colodore';
     FR: 'Colodore'; DE: 'Colodore'; IT: 'Colodore';
     ES: 'Colodore'; PT: 'Colodore'; AF: 'Colodore'),
    (EN: 'ZX Spectrum...'; PL: 'ZX Spectrum...'; CS: 'ZX Spectrum...';
     FR: 'ZX Spectrum…'; DE: 'ZX Spectrum...'; IT: 'ZX Spectrum...';
     ES: 'ZX Spectrum...'; PT: 'ZX Spectrum...'; AF: 'ZX Spectrum...'),
    (EN: 'ZX Spectrum palette'; PL: 'Paleta ZX Spectrum'; CS: 'Paleta ZX Spectrum';
     FR: 'Palette ZX Spectrum'; DE: 'ZX-Spectrum-Palette'; IT: 'Tavolozza ZX Spectrum';
     ES: 'Paleta ZX Spectrum'; PT: 'Paleta ZX Spectrum'; AF: 'ZX Spectrum-palet'),
    (EN: 'ZX Spectrum'; PL: 'ZX Spectrum'; CS: 'ZX Spectrum';
     FR: 'ZX Spectrum'; DE: 'ZX Spectrum'; IT: 'ZX Spectrum';
     ES: 'ZX Spectrum'; PT: 'ZX Spectrum'; AF: 'ZX Spectrum'),
    (EN: 'Map to ZX Spectrum palette with dithering'; PL: 'Mapowanie do palety ZX Spectrum z roztrząsaniem'; CS: 'Mapovat na paletu ZX Spectrum s ditheringem';
     FR: 'Convertir vers la palette ZX Spectrum avec tramage'; DE: 'Auf ZX-Spectrum-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza ZX Spectrum con retinatura';
     ES: 'Convertir a la paleta ZX Spectrum con difuminado'; PT: 'Converter para a paleta ZX Spectrum com reticulação'; AF: 'Karteer na ZX Spectrum-palet met dither'),
    (EN: 'Game Boy — DMG / Pocket...'; PL: 'Game Boy — DMG / Pocket...'; CS: 'Game Boy — DMG / Pocket...';
     FR: 'Game Boy — DMG / Pocket…'; DE: 'Game Boy — DMG / Pocket...'; IT: 'Game Boy — DMG / Pocket...';
     ES: 'Game Boy — DMG / Pocket...'; PT: 'Game Boy — DMG / Pocket...'; AF: 'Game Boy — DMG / Pocket...'),
    (EN: 'Game Boy palette — DMG (green) or Pocket (grey)'; PL: 'Paleta Game Boy — DMG (zielona) albo Pocket (szara)'; CS: 'Paleta Game Boy — DMG (zelená) nebo Pocket (šedá)';
     FR: 'Palette Game Boy — DMG (verte) ou Pocket (grise)'; DE: 'Game-Boy-Palette — DMG (grün) oder Pocket (grau)'; IT: 'Tavolozza Game Boy — DMG (verde) o Pocket (grigia)';
     ES: 'Paleta Game Boy — DMG (verde) o Pocket (gris)'; PT: 'Paleta Game Boy — DMG (verde) ou Pocket (cinzenta)'; AF: 'Game Boy-palet — DMG (groen) of Pocket (grys)'),
    (EN: 'Game Boy'; PL: 'Game Boy'; CS: 'Game Boy';
     FR: 'Game Boy'; DE: 'Game Boy'; IT: 'Game Boy';
     ES: 'Game Boy'; PT: 'Game Boy'; AF: 'Game Boy'),
    (EN: 'Map to Game Boy palette with dithering'; PL: 'Mapowanie do palety Game Boy z roztrząsaniem'; CS: 'Mapovat na paletu Game Boy s ditheringem';
     FR: 'Convertir vers la palette Game Boy avec tramage'; DE: 'Auf Game-Boy-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza Game Boy con retinatura';
     ES: 'Convertir a la paleta Game Boy con difuminado'; PT: 'Converter para a paleta Game Boy com reticulação'; AF: 'Karteer na Game Boy-palet met dither'),
    (EN: 'DMG (green)'; PL: 'DMG (zielony)'; CS: 'DMG (zelená)';
     FR: 'DMG (vert)'; DE: 'DMG (grün)'; IT: 'DMG (verde)';
     ES: 'DMG (verde)'; PT: 'DMG (verde)'; AF: 'DMG (groen)'),
    (EN: 'Pocket (grey)'; PL: 'Pocket (szary)'; CS: 'Pocket (šedá)';
     FR: 'Pocket (gris)'; DE: 'Pocket (grau)'; IT: 'Pocket (grigia)';
     ES: 'Pocket (gris)'; PT: 'Pocket (cinzenta)'; AF: 'Pocket (grys)'),
    (EN: 'NES (Nestopia)...'; PL: 'NES (Nestopia)...'; CS: 'NES (Nestopia)...';
     FR: 'NES (Nestopia)…'; DE: 'NES (Nestopia)...'; IT: 'NES (Nestopia)...';
     ES: 'NES (Nestopia)...'; PT: 'NES (Nestopia)...'; AF: 'NES (Nestopia)...'),
    (EN: 'NES palette (Nestopia)'; PL: 'Paleta NES (Nestopia)'; CS: 'Paleta NES (Nestopia)';
     FR: 'Palette NES (Nestopia)'; DE: 'NES-Palette (Nestopia)'; IT: 'Tavolozza NES (Nestopia)';
     ES: 'Paleta NES (Nestopia)'; PT: 'Paleta NES (Nestopia)'; AF: 'NES-palet (Nestopia)'),
    (EN: 'NES — Nestopia'; PL: 'NES — Nestopia'; CS: 'NES — Nestopia';
     FR: 'NES — Nestopia'; DE: 'NES — Nestopia'; IT: 'NES — Nestopia';
     ES: 'NES — Nestopia'; PT: 'NES — Nestopia'; AF: 'NES — Nestopia'),
    (EN: 'Map to NES Nestopia palette with dithering'; PL: 'Mapowanie do palety NES Nestopia z roztrząsaniem'; CS: 'Mapovat na paletu NES Nestopia s ditheringem';
     FR: 'Convertir vers la palette NES Nestopia avec tramage'; DE: 'Auf NES-Nestopia-Palette mit Dithering abbilden'; IT: 'Converti nella tavolozza NES Nestopia con retinatura';
     ES: 'Convertir a la paleta NES Nestopia con difuminado'; PT: 'Converter para a paleta NES Nestopia com reticulação'; AF: 'Karteer na NES Nestopia-palet met dither'),
    (EN: 'Pattern (retro)'; PL: 'Wzór (retro)'; CS: 'Vzor (retro)';
     FR: 'Motif (rétro)'; DE: 'Muster (Retro)'; IT: 'Motivo (retro)';
     ES: 'Patrón (retro)'; PT: 'Padrão (retro)'; AF: 'Patroon (retro)'),
    (EN: 'Floyd–Steinberg (smooth)'; PL: 'Floyd-Steinberg (wygładzony)'; CS: 'Floyd–Steinberg (hladký)';
     FR: 'Floyd–Steinberg (lissé)'; DE: 'Floyd–Steinberg (weich)'; IT: 'Floyd–Steinberg (uniforme)';
     ES: 'Floyd–Steinberg (suave)'; PT: 'Floyd–Steinberg (suave)'; AF: 'Floyd–Steinberg (glad)'),
    (EN: 'The selected mode is very slow for large images.\nFor images above 2 MP preview and applying the effect may take several minutes.\nOther modes are much faster.'; PL: 'Wybrany tryb jest bardzo wolny dla dużych zdjęć.\nDla zdjęć powyżej 2 MP podgląd i zastosowanie efektu mogą zająć kilka minut.\nInne tryby są znacznie szybsze.'; CS: 'Vybraný režim je velmi pomalý pro velké obrázky.\nU obrázků nad 2 MP může náhled a aplikace efektu trvat několik minut.\nJiné režimy jsou mnohem rychlejší.';
     FR: 'Le mode sélectionné est très lent pour les grandes images.\nPour les images de plus de 2 MP, l’aperçu et l’application de l’effet peuvent prendre plusieurs minutes.\nLes autres modes sont beaucoup plus rapides.'; DE: 'Der gewählte Modus ist bei großen Bildern sehr langsam.\nBei Bildern über 2 MP können Vorschau und Anwendung des Effekts mehrere Minuten dauern.\nAndere Modi sind deutlich schneller.'; IT: 'La modalità selezionata è molto lenta per immagini di grandi dimensioni.\nPer immagini superiori a 2 MP l''anteprima e l''applicazione dell''effetto possono richiedere diversi minuti.\nLe altre modalità sono molto più veloci.';
     ES: 'El modo seleccionado es muy lento para imágenes grandes.\nEn imágenes de más de 2 MP, la vista previa y la aplicación del efecto pueden tardar varios minutos.\nLos demás modos son mucho más rápidos.'; PT: 'O modo selecionado é muito lento para imagens grandes.\nPara imagens com mais de 2 MP, a pré-visualização e a aplicação do efeito podem demorar vários minutos.\nOs outros modos são muito mais rápidos.'; AF: 'Die geselekteerde modus is baie stadig vir groot beelde.\nVir beelde groter as 2 MP kan voorskou en toepassing van die effek etlike minute duur.\nAnder modusse is baie vinniger.'),
    (EN: 'Performance...'; PL: 'Wydajność...'; CS: 'Výkon...';
     FR: 'Performances…'; DE: 'Leistung...'; IT: 'Prestazioni...';
     ES: 'Rendimiento...'; PT: 'Desempenho...'; AF: 'Werkverrigting...'),
    (EN: 'Downscale photos on opening to:'; PL: 'Zmniejszaj zdjęcia przy otwieraniu do:'; CS: 'Při otevírání zmenšovat fotografie na:';
     FR: 'Réduire les photos à l''ouverture à :'; DE: 'Fotos beim Öffnen verkleinern auf:'; IT: 'Riduci le foto all''apertura a:';
     ES: 'Reducir las fotos al abrirlas a:'; PT: 'Reduzir as fotos ao abrir para:'; AF: 'Verklein foto''s by oopmaak na:'),
    (EN: 'Image'; PL: 'Obraz'; CS: 'Obrázek';
     FR: 'Image'; DE: 'Bild'; IT: 'Immagine';
     ES: 'Imagen'; PT: 'Imagem'; AF: 'Beeld'),
    (EN: 'Full HD (1920 × 1080)'; PL: 'Full HD (1920 × 1080)'; CS: 'Full HD (1920 × 1080)';
     FR: 'Full HD (1920 × 1080)'; DE: 'Full HD (1920 × 1080)'; IT: 'Full HD (1920 × 1080)';
     ES: 'Full HD (1920 × 1080)'; PT: 'Full HD (1920 × 1080)'; AF: 'Volle HD (1920 × 1080)'),
    (EN: '4K (3840 × 2160)'; PL: '4K (3840 × 2160)'; CS: '4K (3840 × 2160)';
     FR: '4K (3840 × 2160)'; DE: '4K (3840 × 2160)'; IT: '4K (3840 × 2160)';
     ES: '4K (3840 × 2160)'; PT: '4K (3840 × 2160)'; AF: '4K (3840 × 2160)'),
    (EN: 'Performance and maximum working resolution'; PL: 'Wydajność i maksymalna rozdzielczość robocza'; CS: 'Výkon a maximální pracovní rozlišení';
     FR: 'Performances et résolution maximale de fonctionnement'; DE: 'Leistung und maximale Arbeitsauflösung'; IT: 'Prestazioni e risoluzione massima di lavoro';
     ES: 'Rendimiento y resolución máxima de trabajo'; PT: 'Desempenho e máxima resolução de trabalho'; AF: 'Werkingsverrigting en maksimum werkresolusie'),
    (EN: 'SVGA (800 × 600)'; PL: 'SVGA (800 × 600)'; CS: 'SVGA (800 × 600)';
     FR: 'SVGA (800 × 600)'; DE: 'SVGA (800 × 600)'; IT: 'SVGA (800 × 600)';
     ES: 'SVGA (800 × 600)'; PT: 'SVGA (800 × 600)'; AF: 'SVGA (800 × 600)'),
    (EN: 'Cyan'; PL: 'Cyan'; CS: 'Azurová';
     FR: 'Cyan'; DE: 'Cyan'; IT: 'Ciano';
     ES: 'Cian'; PT: 'Ciano'; AF: 'Siaan'),
    (EN: 'Magenta'; PL: 'Magenta'; CS: 'Purpurová';
     FR: 'Magenta'; DE: 'Magenta'; IT: 'Magenta';
     ES: 'Magenta'; PT: 'Magenta'; AF: 'Magenta'),
    (EN: 'Yellow'; PL: 'Żółty'; CS: 'Žlutá';
     FR: 'Jaune'; DE: 'Gelb'; IT: 'Giallo';
     ES: 'Amarillo'; PT: 'Amarelo'; AF: 'Geel'),
    (EN: 'Orange'; PL: 'Pomarańczowy'; CS: 'Oranžová';
     FR: 'Orange'; DE: 'Orange'; IT: 'Arancione';
     ES: 'Naranja'; PT: 'Laranja'; AF: 'Oranje'),
    (EN: 'Pink'; PL: 'Różowy'; CS: 'Růžová';
     FR: 'Rose'; DE: 'Rosa'; IT: 'Rosa';
     ES: 'Rosa'; PT: 'Rosa'; AF: 'Pienk'),
    (EN: 'Navy'; PL: 'Granatowy'; CS: 'Tmavě modrá';
     FR: 'Bleu marine'; DE: 'Marineblau'; IT: 'Blu marino';
     ES: 'Azul marino'; PT: 'Azul-marinho'; AF: 'Vlootblou'),
    (EN: 'Purple'; PL: 'Fioletowy'; CS: 'Fialová';
     FR: 'Violet'; DE: 'Lila'; IT: 'Viola';
     ES: 'Púrpura'; PT: 'Roxo'; AF: 'Pers'),
    (EN: 'Turquoise'; PL: 'Turkusowy'; CS: 'Tyrkysová';
     FR: 'Turquoise'; DE: 'Türkis'; IT: 'Turchese';
     ES: 'Turquesa'; PT: 'Turquesa'; AF: 'Turkoois'),
    (EN: 'Coral'; PL: 'Koralowy'; CS: 'Korálová';
     FR: 'Corail'; DE: 'Koralle'; IT: 'Corallo';
     ES: 'Coral'; PT: 'Coral'; AF: 'Koraal'),
    (EN: 'Burgundy'; PL: 'Burgund'; CS: 'Vínová';
     FR: 'Bordeaux'; DE: 'Burgunderrot'; IT: 'Bordeaux';
     ES: 'Burdeos'; PT: 'Bordô'; AF: 'Bourgondië'),
    (EN: 'Mint'; PL: 'Miętowy'; CS: 'Mátová';
     FR: 'Menthe'; DE: 'Minze'; IT: 'Menta';
     ES: 'Menta'; PT: 'Menta'; AF: 'Ment'),
    (EN: 'Ink palette...'; PL: 'Paleta farb...'; CS: 'Paleta tiskových barev...';
     FR: 'Palette d’encres…'; DE: 'Druckfarbenpalette...'; IT: 'Tavolozza di inchiostri...';
     ES: 'Paleta de tintas...'; PT: 'Paleta de tintas...'; AF: 'Inkpalet...'),
    (EN: 'Number of layers:'; PL: 'Liczba warstw:'; CS: 'Počet vrstev:';
     FR: 'Nombre de calques :'; DE: 'Anzahl der Ebenen:'; IT: 'Numero di livelli:';
     ES: 'Número de capas:'; PT: 'Número de camadas:'; AF: 'Aantal lae:'),
    (EN: 'Layer 1...'; PL: 'Warstwa 1...'; CS: 'Vrstva 1...';
     FR: 'Calque 1…'; DE: 'Ebene 1...'; IT: 'Livello 1...';
     ES: 'Capa 1...'; PT: 'Camada 1...'; AF: 'Laag 1...'),
    (EN: 'Layer 2...'; PL: 'Warstwa 2...'; CS: 'Vrstva 2...';
     FR: 'Calque 2…'; DE: 'Ebene 2...'; IT: 'Livello 2...';
     ES: 'Capa 2...'; PT: 'Camada 2...'; AF: 'Laag 2...'),
    (EN: 'Layer 3...'; PL: 'Warstwa 3...'; CS: 'Vrstva 3...';
     FR: 'Calque 3…'; DE: 'Ebene 3...'; IT: 'Livello 3...';
     ES: 'Capa 3...'; PT: 'Camada 3...'; AF: 'Laag 3...'),
    (EN: 'Layer 4...'; PL: 'Warstwa 4...'; CS: 'Vrstva 4...';
     FR: 'Calque 4…'; DE: 'Ebene 4...'; IT: 'Livello 4...';
     ES: 'Capa 4...'; PT: 'Camada 4...'; AF: 'Laag 4...'),
    (EN: 'Layer 5...'; PL: 'Warstwa 5...'; CS: 'Vrstva 5...';
     FR: 'Calque 5…'; DE: 'Ebene 5...'; IT: 'Livello 5...';
     ES: 'Capa 5...'; PT: 'Camada 5...'; AF: 'Laag 5...'),
    (EN: 'Pick'; PL: 'Wybierz'; CS: 'Výběr';
     FR: 'Sélectionner'; DE: 'Auswahl'; IT: 'Seleziona';
     ES: 'Seleccionar'; PT: 'Selecionar'; AF: 'Kies'),
    (EN: 'Prepare for screenprint (t-shirts)...'; PL: 'Przygotowanie do nadruku (koszulki)...'; CS: 'Příprava na sítotisk (trička)...';
     FR: 'Préparation pour la sérigraphie (t-shirts)…'; DE: 'Vorbereitung für Siebdruck (T-Shirts)...'; IT: 'Prepara per la serigrafia (magliette)...';
     ES: 'Preparar para serigrafía (camisetas)...'; PT: 'Preparar para serigrafia (t-shirts)...'; AF: 'Berei voor vir skermdruk (t-hemde)...'),
    (EN: 'T-Shirt Design...'; PL: 'Tworzenie nadruku...'; CS: 'Návrh trička...';
     FR: 'Conception du t-shirt…'; DE: 'T-Shirt-Design...'; IT: 'Design per magliette...';
     ES: 'Diseño de camiseta...'; PT: 'Design da t-shirt...'; AF: 'T-hempontwerp...'),
    (EN: 'Number of colours:'; PL: 'Liczba kolorów:'; CS: 'Počet barev:';
     FR: 'Nombre de couleurs :'; DE: 'Anzahl der Farben:'; IT: 'Numero di colori:';
     ES: 'Número de colores:'; PT: 'Número de cores:'; AF: 'Aantal kleure:'),
    (EN: '2. Colour to ink mapping'; PL: '2. Mapowanie kolorów na farby'; CS: '2. Mapování barev na inkoust';
     FR: '2. Correspondance couleur/encre'; DE: '2. Farbzuordnung'; IT: '2. Mappatura colore-inchiostro';
     ES: '2. Mapeo de color a tinta'; PT: '2. Mapeamento de cores para tinta'; AF: '2. Kleur-na-ink-kartering'),
    (EN: '3. Detail cleanup'; PL: '3. Oczyszczenie detalu'; CS: '3. Vyčištění detailů';
     FR: '3. Nettoyage des détails'; DE: '3. Detailbereinigung'; IT: '3. Pulizia dettagli';
     ES: '3. Limpieza de detalles'; PT: '3. Limpeza de pormenores'; AF: '3. Detail-opruiming'),
    (EN: 'Min. area (px):'; PL: 'Min. obszar (px):'; CS: 'Min. plocha (px):';
     FR: 'Surface minimale (px) :'; DE: 'Mindestfläche (px):'; IT: 'Area minima (px):';
     ES: 'Área mínima (px):'; PT: 'Área mínima (px):'; AF: 'Min. gebied (px):'),
    (EN: 'Pick ink'; PL: 'Przypisz farbę'; CS: 'Výběr inkoustu';
     FR: 'Sélection de l’encre'; DE: 'Farbe auswählen'; IT: 'Seleziona inchiostro';
     ES: 'Seleccionar tinta'; PT: 'Selecionar tinta'; AF: 'Kies ink'),
    (EN: 'Ink:'; PL: 'Farba:'; CS: 'Inkoust:';
     FR: 'Encre :'; DE: 'Farbe:'; IT: 'Inchiostro:';
     ES: 'Tinta:'; PT: 'Tinta:'; AF: 'Ink:'),
    (EN: 'Simulate screenprint raster'; PL: 'Symuluj raster sitodruku'; CS: 'Simulace rastru sítotisku';
     FR: 'Simulation raster de la sérigraphie'; DE: 'Siebdruckraster simulieren'; IT: 'Simula raster serigrafia';
     ES: 'Simular trama de serigrafía'; PT: 'Simular raster de serigrafia'; AF: 'Simuleer skermdrukraster'),
    (EN: 'T-Shirt pipeline'; PL: 'Pipeline koszulki'; CS: 'Výroba triček';
     FR: 'Processus de fabrication des t-shirts'; DE: 'T-Shirt-Produktionsprozess'; IT: 'Produzione di magliette';
     ES: 'Proceso de producción de camisetas'; PT: 'Produção de t-shirts'; AF: 'T-hemp pyplyn'),
    (EN: '1. Posterisation'; PL: '1. Posteryzacja'; CS: '1. Posterizace';
     FR: '1. Postérisation'; DE: '1. Posterisierung'; IT: '1. Posterizzazione';
     ES: '1. Posterización'; PT: '1. Posterização'; AF: '1. Posterisering'),
    (EN: 'Islands removed:'; PL: 'Usunięte wyspy:'; CS: 'Odstranění ostrůvků:';
     FR: 'Suppression des zones :'; DE: 'Inseln entfernt:'; IT: 'Isole rimosse:';
     ES: 'Islas eliminadas:'; PT: 'Ilhas removidas:'; AF: 'Eilandjies verwyder:'),
    (EN: 'T-Shirt Design'; PL: 'Tworzenie nadruku'; CS: 'Návrh trička';
     FR: 'Conception du t-shirt'; DE: 'T-Shirt-Design'; IT: 'Design per magliette';
     ES: 'Diseño de camiseta'; PT: 'Design da t-shirt'; AF: 'T-hempontwerp'),
    (EN: 'Smooth preview scaling'; PL: 'Płynne skalowanie podglądu'; CS: 'Plynulé škálování náhledu';
     FR: 'Adoucissement de l’aperçu'; DE: 'Glatte Vorschau-Skalierung'; IT: 'Scalatura fluida dell''anteprima';
     ES: 'Escalado suave de la vista previa'; PT: 'Escala suave da pré-visualização'; AF: 'Vloeiende voorskou-skaal'),
    (EN: 'Performance measurement'; PL: 'Pomiar wydajności'; CS: 'Měření výkonu';
     FR: 'Mesure des performances'; DE: 'Leistungsmessung'; IT: 'Misura delle prestazioni';
     ES: 'Medición del rendimiento'; PT: 'Medição do desempenho'; AF: 'Meting van werkverrigting'),
    (EN: 'This test will measure the speed of 12 image processing effects.\nDuration: from a few seconds to several minutes -\ndepends on image resolution and CPU power.'; PL: 'Test wydajności sprawdzi szybkość 12 operacji graficznych.\nCzas trwania: od kilkunastu sekund do kilku minut —\nzależy od rozdzielczości obrazka i mocy procesora.'; CS: 'Tento test změří rychlost 12 efektů zpracování obrazu.\nDoba trvání: od několika sekund do několika minut -\nzávisí na rozlišení obrazu a výkonu procesoru.';
     FR: 'Ce test mesure la vitesse de 12 effets de traitement d’image. Durée : de quelques secondes à plusieurs minutes, selon la résolution de l’image et la puissance du processeur.'; DE: 'Dieser Test misst die Geschwindigkeit von 12 Bildverarbeitungseffekten.\nDauer: von wenigen Sekunden bis zu mehreren Minuten – abhängig von Bildauflösung und CPU-Leistung.'; IT: 'Questo test misurerà la velocità di 12 effetti di elaborazione delle immagini.\nDurata: da pochi secondi a diversi minuti -\ndipende dalla risoluzione dell''immagine e dalla potenza della CPU.';
     ES: 'Esta prueba medirá la velocidad de 12 efectos de procesamiento de imágenes.\nDuración: de unos segundos a varios minutos,\ndepende de la resolución de la imagen y la potencia de la CPU.'; PT: 'Este teste irá medir a velocidade de 12 efeitos de processamento de imagem. Duração: de alguns segundos a vários minutos - depende da resolução da imagem e da capacidade da CPU.'; AF: 'Hierdie toets sal die spoed van 12 beeldverwerkingseffekte meet.\nDuur: van ''n paar sekondes tot ''n paar minute -\nhang af van beeldresolusie en SVE-krag.'),
    (EN: 'Performance test'; PL: 'Test wydajności'; CS: 'Test výkonu';
     FR: 'Test de performances'; DE: 'Leistungstest'; IT: 'Test delle prestazioni';
     ES: 'Prueba de rendimiento'; PT: 'Teste de desempenho'; AF: 'Werkverrigtingstoets'),
    (EN: 'Preparing image...'; PL: 'Przygotowanie obrazu...'; CS: 'Příprava obrazu...';
     FR: 'Préparation de l’image…'; DE: 'Bild wird vorbereitet...'; IT: 'Preparazione dell''immagine...';
     ES: 'Preparando la imagen...'; PT: 'Preparar imagem...'; AF: 'Berei beeld voor...'),
    (EN: 'Image: %s (%d×%d)'; PL: 'Obraz: %s (%d×%d)'; CS: 'Obrázek: %s (%d×%d)';
     FR: 'Image : %s (%d×%d)'; DE: 'Bild: %s (%d×%d)'; IT: 'Immagine: %s (%d×%d)';
     ES: 'Imagen: %s (%d×%d)'; PT: 'Imagem: %s (%d×%d)'; AF: 'Beeld: %s (%d×%d)'),
    (EN: '%s: %.2n ms (avg of %d)'; PL: '%s: %.2n ms (śr. z %d)'; CS: '%s: %.2n ms (průměr %d)';
     FR: '%s : %.2n ms (moyenne sur %d)'; DE: '%s: %.2n ms (Durchschnitt von %d)'; IT: '%s: %.2n ms (media di %d)';
     ES: '%s: %.2n ms (promedio de %d)'; PT: '%s: %.2n ms (média de %d)'; AF: '%s: %.2n ms (gemiddeld van %d)'),
    (EN: 'Time: %d min %d s'; PL: 'Czas testu: %d min %d s'; CS: 'Čas: %d min %d s';
     FR: 'Temps : %d min %d s'; DE: 'Zeit: %d min %d s'; IT: 'Tempo: %d min %d s';
     ES: 'Tiempo: %d min %d s'; PT: 'Tempo: %d min %d s'; AF: 'Tyd: %d min %d s'),
    (EN: '(aborted)'; PL: '(przerwane)'; CS: '(přerušeno)';
     FR: '(abandonné)'; DE: '(abgebrochen)'; IT: '(interrotto)';
     ES: '(abortada)'; PT: '(abortado)'; AF: '(gestop)'),
    (EN: 'Hardest: %s (%.2f ms).'; PL: 'Najcięższym wyzwaniem okazał się: %s (%.2f ms).'; CS: 'Nejtěžší: %s (%.2f ms).';
     FR: 'Test le plus difficile : %s (%.2f ms).'; DE: 'Maximale Belastung: %s (%.2f ms).'; IT: 'Più difficile: %s (%.2f ms).';
     ES: 'Máxima exigencia: %s (%.2f ms).'; PT: 'Mais difícil: %s (%.2f ms).'; AF: 'Moeilikste: %s (%.2f ms).'),
    (EN: 'Performance results'; PL: 'Wyniki benchmarka'; CS: 'Výsledky výkonu';
     FR: 'Résultats de performance'; DE: 'Leistungsergebnisse'; IT: 'Risultati delle prestazioni';
     ES: 'Resultados de rendimiento'; PT: 'Resultados de desempenho'; AF: 'Prestasieresultate'),
    (EN: 'Cross process'; PL: 'Błędne wywołanie'; CS: 'Křížový proces';
     FR: 'Traduction croisée'; DE: 'Cross-Prozess'; IT: 'Cross-process';
     ES: 'Proceso cruzado'; PT: 'Processamento cruzado'; AF: 'Kruisproses'),
    (EN: 'Bas-relief'; PL: 'Płaskorzeźba'; CS: 'Basreliéf';
     FR: 'Bas-relief'; DE: 'Basrelief'; IT: 'Bassorilievo';
     ES: 'Bajo relieve'; PT: 'Baixo-relevo'; AF: 'Bas-reliëf'),
    (EN: 'Language'; PL: 'Język'; CS: 'Jazyk';
     FR: 'Langue'; DE: 'Sprache'; IT: 'Lingua';
     ES: 'Idioma'; PT: 'Idioma'; AF: 'Taal'),
    (EN: 'NES (Nestopia)'; PL: 'NES (Nestopia)'; CS: 'NES (Nestopia)';
     FR: 'NES (Nestopia)'; DE: 'NES (Nestopia)'; IT: 'NES (Nestopia)';
     ES: 'NES (Nestopia)'; PT: 'NES (Nestopia)'; AF: 'NES (Nestopia)'),
    (EN: 'HAM8 (64 colours)'; PL: 'HAM8 (64 kolory)'; CS: 'HAM8 (64 barev)';
     FR: 'HAM8 (64 couleurs)'; DE: 'HAM8 (64 Farben)'; IT: 'HAM8 (64 colori)';
     ES: 'HAM8 (64 colores)'; PT: 'HAM8 (64 cores)'; AF: 'HAM8 (64 kleure)'),
    (EN: 'HAM6 (16 colours)'; PL: 'HAM6 (16 kolorów)'; CS: 'HAM6 (16 barev)';
     FR: 'HAM6 (16 couleurs)'; DE: 'HAM6 (16 Farben)'; IT: 'HAM6 (16 colori)';
     ES: 'HAM6 (16 colores)'; PT: 'HAM6 (16 cores)'; AF: 'HAM6 (16 kleure)'),
    (EN: 'Emergo'; PL: 'Emergo'; CS: 'Emergo';
     FR: 'Emergo'; DE: 'Emergo'; IT: 'Emergo';
     ES: 'Emergo'; PT: 'Emergo'; AF: 'Emergo'),
    (EN: 'Measure the performance of graphic effects'; PL: 'Mierzy wydajność efektów graficznych'; CS: 'Měření výkonu grafických efektů';
     FR: 'Mesure des performances des effets graphiques'; DE: 'Leistung grafischer Effekte messen'; IT: 'Misura le prestazioni degli effetti grafici';
     ES: 'Medir el rendimiento de los efectos gráficos'; PT: 'Medir o desempenho dos efeitos gráficos'; AF: 'Meet die prestasie van grafiese effekte'),
    (EN: 'Processing'; PL: 'Przetwarzanie'; CS: 'Zpracování';
     FR: 'Traitement'; DE: 'Verarbeitung'; IT: 'Elaborazione';
     ES: 'Procesamiento'; PT: 'Processamento'; AF: 'Verwerking'),
    (EN: 'Brush radius (1-30):'; PL: 'Promień pędzla (1–30):'; CS: 'Poloměr štětce (1-30):';
     FR: 'Rayon du pinceau (1-30) :'; DE: 'Pinselradius (1–30):'; IT: 'Raggio del pennello (1-30):';
     ES: 'Radio del pincel (1-30):'; PT: 'Raio do pincel (1-30):'; AF: 'Kwasradius (1-30):'),
    (EN: 'Glitch...'; PL: 'Glitch...'; CS: 'Závada...';
     FR: 'Défauts…'; DE: 'Glitch...'; IT: 'Glitch...';
     ES: 'Fallo...'; PT: 'Falha...'; AF: 'Fout...'),
    (EN: 'Digital image distortion — RGB shift, noise, horizontal slice shift'; PL: 'Cyfrowe zakłócenia obrazu — przesunięcie RGB, szum, pasma poziome'; CS: 'Digitální zkreslení obrazu — posun RGB, šum, horizontální posun řezu';
     FR: 'Distorsion de l’image numérique — Décalage RVB, bruit, décalage horizontal'; DE: 'Digitale Bildverzerrung – RGB-Verschiebung, Rauschen, horizontale Schnittverschiebung'; IT: 'Distorsione dell''immagine digitale: spostamento RGB, rumore, spostamento orizzontale delle sezioni';
     ES: 'Distorsión de la imagen digital: desplazamiento RGB, ruido, desplazamiento de corte horizontal'; PT: 'Distorção da imagem digital — deslocamento RGB, ruído, deslocamento horizontal das fatias'; AF: 'Digitale beeldvervorming — RGB-verskuiwing, geraas, horisontale snyverskuiwing'),
    (EN: 'RGB Shift:'; PL: 'Przesunięcie kanałów RGB:'; CS: 'Posun RGB:';
     FR: 'Décalage RVB :'; DE: 'RGB-Verschiebung:'; IT: 'Spostamento RGB:';
     ES: 'Desplazamiento RGB:'; PT: 'Deslocamento RGB:'; AF: 'RGB-verskuiwing:'),
    (EN: 'Line jitter:'; PL: 'Drżenie linii:'; CS: 'Chvění řádků:';
     FR: 'Scintillement des lignes :'; DE: 'Zeilenzittern:'; IT: 'Jitter delle linee:';
     ES: 'Vibración de línea:'; PT: 'Tremor de linha:'; AF: 'Lynjitter:'),
    (EN: 'Noise:'; PL: 'Szum:'; CS: 'Šum:';
     FR: 'Bruit :'; DE: 'Rauschen:'; IT: 'Rumore:';
     ES: 'Ruido:'; PT: 'Ruído:'; AF: 'Geraas:'),
    (EN: 'CRT effect:'; PL: 'Efekt kineskopu (CRT):'; CS: 'Efekt CRT:';
     FR: 'Effet CRT :'; DE: 'CRT-Effekt:'; IT: 'Effetto CRT:';
     ES: 'Efecto CRT:'; PT: 'Efeito CRT:'; AF: 'CRT-effek:'),
    (EN: 'Block loss:'; PL: 'Utrata bloków:'; CS: 'Ztráta bloků:';
     FR: 'Perte de blocs :'; DE: 'Blockverlust:'; IT: 'Perdita di blocchi:';
     ES: 'Pérdida de bloque:'; PT: 'Perda de bloco:'; AF: 'Blokverlies:'),
    (EN: 'Horizontal slice shift:'; PL: 'Przesunięcia pasm poziomych:'; CS: 'Horizontální posun řezu:';
     FR: 'Décalage horizontal :'; DE: 'Horizontale Schnittverschiebung:'; IT: 'Spostamento orizzontale delle sezioni:';
     ES: 'Desplazamiento de corte horizontal:'; PT: 'Deslocamento horizontal das fatias:'; AF: 'Horisontale snyverskuiwing:'),
    (EN: 'Darkens every other line at PAL ratio — higher value = darker gaps'; PL: 'Przyciemnia co drugą linię w proporcji PAL — im wyżej, tym ciemniejsze przerwy'; CS: 'Ztmaví každý druhý řádek při poměru PAL — vyšší hodnota = tmavší mezery';
     FR: 'Assombrit une ligne sur deux au ratio PAL — valeur plus élevée = espaces plus sombres'; DE: 'Verdunkelt jede zweite Zeile im PAL-Verhältnis – höherer Wert = dunklere Zwischenräume'; IT: 'Scurisce una riga sì e una no al rapporto PAL: valore più alto = spazi più scuri';
     ES: 'Oscurece una línea sí y otra no en relación PAL: valor más alto = espacios más oscuros'; PT: 'Escurece uma linha sim, uma linha não na proporção PAL — valor mais elevado = intervalos mais escuros'; AF: 'Verdonker elke ander lyn teen PAL-verhouding — hoër waarde = donkerder gapings'),
    (EN: 'Program website'; PL: 'Strona programu'; CS: 'Webové stránky programu';
     FR: 'Site du programme'; DE: 'Programm-Website'; IT: 'Sito del programma';
     ES: 'Sitio web del programa'; PT: 'Site do programa'; AF: 'Programwebwerf'),
    (EN: 'Open the Fotografista website in your web browser'; PL: 'Otwórz stronę programu Fotografista w przeglądarce'; CS: 'Otevřete webové stránky Fotografista ve webovém prohlížeči';
     FR: 'Ouvrez le site web Fotografista dans votre navigateur'; DE: 'Öffnen Sie die Fotografista-Website in Ihrem Webbrowser'; IT: 'Apri il sito web di Fotografista nel tuo browser';
     ES: 'Abre el sitio web de Fotografista en tu navegador'; PT: 'Abra o site do Fotografista no seu browser'; AF: 'Maak die Fotografista-webwerf in jou webblaaier oop'),
    (EN: 'Mimeograph...'; PL: 'Powielacz...'; CS: 'Cyklostyl...';
     FR: 'Miméographe…'; DE: 'Mimeograph...'; IT: 'Mimeografo...';
     ES: 'Mimeógrafo...'; PT: 'Mimeógrafo...'; AF: 'Mimeograaf...'),
    (EN: 'Mimeograph — ink edges on white background'; PL: 'Powielacz — tuszowe krawędzie na białym tle'; CS: 'Cyklostyl — inkoustové okraje na bílém pozadí';
     FR: 'Miméographe — bords à l’encre sur fond blanc'; DE: 'Mimeograph – Tintenränder auf weißem Hintergrund'; IT: 'Mimeografo: bordi a inchiostro su sfondo bianco';
     ES: 'Mimeógrafo: bordes de tinta sobre fondo blanco'; PT: 'Mimeógrafo — bordas de tinta sobre fundo branco'; AF: 'Mimeograaf — inkrande op wit agtergrond'),
    (EN: 'Mimeograph'; PL: 'Powielacz'; CS: 'Cyklostyl';
     FR: 'Miméographe'; DE: 'Mimeograph'; IT: 'Mimeografo';
     ES: 'Mimeógrafo'; PT: 'Mimeógrafo'; AF: 'Mimeograaf'),
    (EN: 'Granularity:'; PL: 'Ziarnistość:'; CS: 'Zrnitost:';
     FR: 'Granularité :'; DE: 'Körnigkeit:'; IT: 'Granularità:';
     ES: 'Granularidad:'; PT: 'Granularidade:'; AF: 'Korrelrigheid:'),
    (EN: 'Edge sensitivity:'; PL: 'Czułość krawędzi:'; CS: 'Citlivost okrajů:';
     FR: 'Sensibilité des bords :'; DE: 'Randempfindlichkeit:'; IT: 'Sensibilità dei bordi:';
     ES: 'Sensibilidad de borde:'; PT: 'Sensibilidade à borda:'; AF: 'Randgevoeligheid:'),
    (EN: 'Toner intensity:'; PL: 'Intensywność tonera:'; CS: 'Intenzita toneru:';
     FR: 'Intensité du toner :'; DE: 'Tonerintensität:'; IT: 'Intensità del toner:';
     ES: 'Intensidad del tóner:'; PT: 'Intensidade do toner:'; AF: 'Tonerintensiteit:'),
    (EN: 'Game Boy — DMG / Pocket'; PL: 'Game Boy — DMG / Pocket'; CS: 'Game Boy — DMG / Pocket';
     FR: 'Game Boy — DMG / Pocket'; DE: 'Game Boy — DMG / Pocket'; IT: 'Game Boy — DMG / Pocket';
     ES: 'Game Boy — DMG / Pocket'; PT: 'Game Boy — DMG / Pocket'; AF: 'Game Boy — DMG / Pocket'),
    (EN: 'Export PDF...'; PL: 'Eksport PDF...'; CS: 'Exportovat PDF...';
     FR: 'Exporter au format PDF…'; DE: 'PDF exportieren...'; IT: 'Esporta PDF...';
     ES: 'Exportar PDF...'; PT: 'Exportar PDF...'; AF: 'Voer PDF uit...'),
    (EN: 'Export image to PDF file'; PL: 'Zapisuje obraz do pliku PDF'; CS: 'Exportovat obrázek do souboru PDF';
     FR: 'Exporter l’image au format PDF'; DE: 'Bild als PDF-Datei exportieren'; IT: 'Esporta l''immagine in un file PDF';
     ES: 'Exportar imagen a archivo PDF'; PT: 'Exportar imagem para ficheiro PDF'; AF: 'Voer beeld na PDF-lêer uit'),
    (EN: 'Export PDF'; PL: 'Eksport PDF'; CS: 'Exportovat PDF';
     FR: 'Exporter au format PDF'; DE: 'PDF exportieren'; IT: 'Esporta PDF';
     ES: 'Exportar PDF'; PT: 'Exportar PDF'; AF: 'Voer PDF uit'),
    (EN: 'Done.'; PL: 'Gotowe'; CS: 'Hotovo.';
     FR: 'Terminé.'; DE: 'Fertig.'; IT: 'Fatto.';
     ES: 'Listo.'; PT: 'Concluído.'; AF: 'Klaar.'),
    (EN: 'PDF saved successfully.'; PL: 'Plik PDF został pomyślnie zapisany.'; CS: 'PDF úspěšně uloženo.';
     FR: 'PDF enregistré avec succès.'; DE: 'PDF erfolgreich gespeichert.'; IT: 'PDF salvato correttamente.';
     ES: 'PDF guardado correctamente.'; PT: 'PDF guardado com sucesso.'; AF: 'PDF suksesvol gestoor.'),
    (EN: 'Error saving PDF.'; PL: 'Błąd podczas zapisywania pliku PDF.'; CS: 'Chyba při ukládání PDF.';
     FR: 'Erreur lors de l’enregistrement du PDF.'; DE: 'Fehler beim Speichern der PDF-Datei.'; IT: 'Errore durante il salvataggio del PDF.';
     ES: 'Error al guardar el PDF.'; PT: 'Erro ao guardar o PDF.'; AF: 'Fout tydens stoering van PDF.'),
    (EN: 'Export comparison...'; PL: 'Eksport porównania...'; CS: 'Exportovat porovnání...';
     FR: 'Exporter la comparaison…'; DE: 'Vergleich exportieren...'; IT: 'Esporta confronto...';
     ES: 'Exportar comparación...'; PT: 'Exportar comparação...'; AF: 'Voer vergelyking uit...'),
    (EN: 'Export image comparison — side-by-side with original'; PL: 'Zapisuje obraz obok oryginału w jednym pliku'; CS: 'Exportovat porovnání obrázků — vedle sebe s originálem';
     FR: 'Exporter la comparaison d’images — côte à côte avec l’original'; DE: 'Bildvergleich exportieren – neben dem Original'; IT: 'Esporta confronto immagini: affiancate all''originale';
     ES: 'Exportar comparación de imágenes: lado a lado con el original'; PT: 'Exportar comparação de imagens — lado a lado com o original'; AF: 'Voer beeldvergelyking uit — langs mekaar met oorspronklike'),
    (EN: 'Comparison'; PL: 'Porównanie'; CS: 'Porovnání';
     FR: 'Comparaison'; DE: 'Vergleich'; IT: 'Confronto';
     ES: 'Comparación'; PT: 'Comparação'; AF: 'Vergelyking'),
    (EN: 'No file to compare — the image was not opened from a file.'; PL: 'Brak pliku do porównania — obraz nie został otwarty z pliku.'; CS: 'Žádný soubor k porovnání — obrázek nebyl otevřen ze souboru.';
     FR: 'Aucun fichier à comparer — l’image n’a pas été ouverte à partir d’un fichier.'; DE: 'Keine Vergleichsdatei vorhanden – das Bild wurde nicht aus einer Datei geöffnet.'; IT: 'Nessun file da confrontare: l''immagine non è stata aperta da un file.';
     ES: 'No hay archivo para comparar: la imagen no se abrió desde un archivo.'; PT: 'Sem ficheiro para comparar — a imagem não foi aberta a partir de um ficheiro.'; AF: 'Geen lêer om te vergelyk nie — die beeld is nie vanaf ''n lêer oopgemaak nie.'),
    (EN: 'Comparison saved successfully.'; PL: 'Porównanie zostało pomyślnie zapisane.'; CS: 'Porovnání úspěšně uloženo.';
     FR: 'Comparaison enregistrée avec succès.'; DE: 'Vergleich erfolgreich gespeichert.'; IT: 'Confronto salvato correttamente.';
     ES: 'Comparación guardada correctamente.'; PT: 'Comparação guardada com sucesso.'; AF: 'Vergelyking suksesvol gestoor.'),
    (EN: 'Error saving comparison.'; PL: 'Błąd podczas zapisywania porównania.'; CS: 'Chyba při ukládání porovnání.';
     FR: 'Erreur lors de l’enregistrement de la comparaison.'; DE: 'Fehler beim Speichern des Vergleichs.'; IT: 'Errore durante il salvataggio del confronto.';
     ES: 'Error al guardar la comparación.'; PT: 'Erro ao guardar a comparação.'; AF: 'Fout tydens stoering van vergelyking.'),
    (EN: 'Current image'; PL: 'aktualny obraz'; CS: 'Aktuální obrázek';
     FR: 'Image actuelle'; DE: 'Aktuelles Bild'; IT: 'Immagine corrente';
     ES: 'Imagen actual'; PT: 'Imagem atual'; AF: 'Huidige beeld'),
    (EN: 'Fit to size with crop...'; PL: 'Dopasowanie do rozmiaru z przycięciem...'; CS: 'Přizpůsobit velikosti s oříznutím...';
     FR: 'Ajuster à la taille avec recadrage…'; DE: 'An Größe anpassen mit Zuschneiden...'; IT: 'Adatta alle dimensioni con ritaglio...';
     ES: 'Ajustar al tamaño con recorte...'; PT: 'Ajustar ao tamanho com recorte...'; AF: 'Pas by grootte met snoei...'),
    (EN: 'Scale image to target size, cropping excess'; PL: 'Dopasowuje obraz do rozmiaru docelowego i przycina nadmiar'; CS: 'Přizpůsobit obrázek cílové velikosti, oříznout přebytečný obsah';
     FR: 'Redimensionner l’image à la taille cible en recadrant l’excédent'; DE: 'Bild auf Zielgröße skalieren und Überschüssiges abschneiden'; IT: 'Ridimensiona l''immagine alle dimensioni desiderate, ritagliando l''eccesso';
     ES: 'Escalar la imagen al tamaño deseado, recortando el exceso'; PT: 'Redimensionar imagem para o tamanho pretendido, recortando o excesso'; AF: 'Skaal beeld na teikengrootte, oortollige snoei'),
    (EN: 'Full HD 1920 × 1080'; PL: 'Full HD 1920 × 1080'; CS: 'Full HD 1920 × 1080';
     FR: 'Full HD 1920 × 1080'; DE: 'Full HD 1920 × 1080'; IT: 'Full HD 1920 × 1080';
     ES: 'Full HD 1920 × 1080'; PT: 'Full HD 1920 × 1080'; AF: 'Volle HD 1920 × 1080'),
    (EN: 'Fit to size with crop'; PL: 'Dopasowanie do rozmiaru z przycięciem'; CS: 'Přizpůsobit velikosti s oříznutím';
     FR: 'Ajuster à la taille avec recadrage'; DE: 'An Größe anpassen mit Zuschneiden'; IT: 'Adatta alle dimensioni con ritaglio';
     ES: 'Ajustar al tamaño con recorte'; PT: 'Ajustar ao tamanho com recorte'; AF: 'Pas by grootte met snoei'),
    (EN: 'Performance'; PL: 'Wydajność'; CS: 'Výkon';
     FR: 'Performances'; DE: 'Leistung'; IT: 'Prestazioni';
     ES: 'Rendimiento'; PT: 'Desempenho'; AF: 'Werkverrigting'),
    (EN: 'C64 — Pepto / Colodore'; PL: 'C64 — Pepto / Colodore'; CS: 'C64 — Pepto / Colodore';
     FR: 'C64 — Pepto / Colodore'; DE: 'Commodore 64 — Pepto / Colodore'; IT: 'C64 — Pepto / Colodore';
     ES: 'C64 — Pepto / Colodore'; PT: 'C64 — Pepto / Colodore'; AF: 'C64 — Pepto / Colodore'),
    (EN: 'Anchor:'; PL: 'Kotwiczenie:'; CS: 'Ukotvení:';
     FR: 'Point d’ancrage :'; DE: 'Anker:'; IT: 'Punto di ancoraggio:';
     ES: 'Anclaje:'; PT: 'Âncora:'; AF: 'Anker:'),
    (EN: 'Top-left'; PL: 'Lewy górny'; CS: 'Vlevo nahoře';
     FR: 'Haut gauche'; DE: 'Oben links'; IT: 'In alto a sinistra';
     ES: 'Esquina superior izquierda'; PT: 'Canto superior esquerdo'; AF: 'Links bo'),
    (EN: 'Top-right'; PL: 'Prawy górny'; CS: 'Vpravo nahoře';
     FR: 'Haut droit'; DE: 'Oben rechts'; IT: 'In alto a destra';
     ES: 'Esquina superior derecha'; PT: 'Canto superior direito'; AF: 'Regs bo'),
    (EN: 'Bottom-left'; PL: 'Lewy dolny'; CS: 'Vlevo dole';
     FR: 'Bas gauche'; DE: 'Unten links'; IT: 'In basso a sinistra';
     ES: 'Esquina inferior izquierda'; PT: 'Canto inferior esquerdo'; AF: 'Links onder'),
    (EN: 'Bottom-right'; PL: 'Prawy dolny'; CS: 'Vpravo dole';
     FR: 'Bas droit'; DE: 'Unten rechts'; IT: 'In basso a destra';
     ES: 'Esquina inferior derecha'; PT: 'Canto inferior direito'; AF: 'Regs onder'),
    (EN: 'Apply resize with crop'; PL: 'Zastosuj dopasowanie z przycięciem'; CS: 'Použít změnu velikosti s oříznutím';
     FR: 'Appliquer le redimensionnement avec recadrage'; DE: 'Größenänderung mit Zuschneiden anwenden'; IT: 'Applica ridimensionamento con ritaglio';
     ES: 'Aplicar redimensionamiento con recorte'; PT: 'Aplicar redimensionamento com recorte'; AF: 'Pas grootte met snoei toe'),
    (EN: 'Cancel resize with crop'; PL: 'Anuluj dopasowanie'; CS: 'Zrušit změnu velikosti s oříznutím';
     FR: 'Annuler le redimensionnement avec recadrage'; DE: 'Größenänderung mit Zuschneiden abbrechen'; IT: 'Annulla ridimensionamento con ritaglio';
     ES: 'Cancelar redimensionamiento con recorte'; PT: 'Cancelar redimensionamento com recorte'; AF: 'Kanselleer grootte met snoei'),
    (EN: 'Image was not loaded from a file.\nFit-to-size with crop will use the current image\nwhich may have lower resolution due to Performance settings.'; PL: 'Obraz nie został wczytany z pliku.\nDopasowanie do rozmiaru użyje bieżącego obrazu,\nktóry może mieć niższą rozdzielczość z powodu ustawień Wydajności.'; CS: 'Obrázek nebyl načten ze souboru.\nPřizpůsobení velikosti s oříznutím použije aktuální obrázek\nkterý může mít nižší rozlišení kvůli nastavení výkonu.';
     FR: 'L’image n’a pas été chargée à partir d’un fichier.\nL’option « Ajuster à la taille avec recadrage » utilisera l’image actuelle,\ndont la résolution peut être inférieure en raison des paramètres de performance.'; DE: 'Bild wurde nicht aus einer Datei geladen.\nBei „An Größe anpassen mit Zuschneiden“ wird das aktuelle Bild verwendet.\nDas kann aufgrund der Leistungseinstellungen eine geringere Auflösung haben.'; IT: 'L''immagine non è stata caricata da un file.\nL''opzione «Adatta alle dimensioni con ritaglio» utilizzerà l''immagine corrente\nche potrebbe avere una risoluzione inferiore a causa delle impostazioni delle prestazioni.';
     ES: 'La imagen no se cargó desde un archivo.\nEl ajuste al tamaño con recorte utilizará la imagen actual,\nque puede tener una resolución menor debido a la configuración de rendimiento.'; PT: 'A imagem não foi carregada a partir de um ficheiro. \nA opção «Ajustar ao tamanho com recorte» utilizará a imagem atual,\nque pode ter uma resolução inferior devido às definições de desempenho.'; AF: 'Beeld is nie van ''n lêer gelaai nie.\nPas by grootte met snoei sal die huidige beeld gebruik\nwat dalk ''n laer resolusie het as gevolg van Werkverrigting-instellings.'),
    (EN: 'Tools'; PL: 'Narzędzia'; CS: 'Nástroje';
     FR: 'Outils'; DE: 'Werkzeuge'; IT: 'Strumenti';
     ES: 'Herramientas'; PT: 'Ferramentas'; AF: 'Gereedskap'),
    (EN: 'Launcher'; PL: 'Wyrzutnia'; CS: 'Spouštěč';
     FR: 'Lanceur'; DE: 'Starter'; IT: 'Avviatore';
     ES: 'Iniciador'; PT: 'Inicializador'; AF: 'Lanseerder'),
    (EN: 'Colour depth'; PL: 'Głębia koloru'; CS: 'Barevná hloubka';
     FR: 'Profondeur de couleur'; DE: 'Farbtiefe'; IT: 'Profondità colore';
     ES: 'Profundidad de color'; PT: 'Profundidade de cor'; AF: 'Kleurdiepte'),
    (EN: 'Loading engine'; PL: 'Silnik wczytywania'; CS: 'Načítací modul';
     FR: 'Moteur de chargement'; DE: 'Lade‑Modul'; IT: 'Motore di caricamento';
     ES: 'Motor de carga'; PT: 'Motor de carregamento'; AF: 'Laaienjin'),
    (EN: 'Quick action launcher'; PL: 'Wyrzutnia szybkich operacji'; CS: 'Spouštěč rychlých akcí';
     FR: 'Lanceur d’actions rapides'; DE: 'Schnellaktions‑Starter'; IT: 'Avviatore azioni rapide';
     ES: 'Iniciador de acciones rápidas'; PT: 'Inicializador de ações rápidas'; AF: 'Snelle‑aksie‑lanseerder'),
    (EN: 'Program registered'; PL: 'Program zarejestrowany'; CS: 'Program zaregistrován';
     FR: 'Programme enregistré'; DE: 'Programm registriert'; IT: 'Programma registrato';
     ES: 'Programa registrado'; PT: 'Programa registado'; AF: 'Program geregistreer'),
    (EN: 'Enter licence key'; PL: 'Wprowadź klucz licencyjny'; CS: 'Zadejte licenční klíč';
     FR: 'Saisir la clé de licence'; DE: 'Lizenzschlüssel eingeben'; IT: 'Inserire la chiave di licenza';
     ES: 'Introducir la clave de licencia'; PT: 'Introduzir a chave de licença'; AF: 'Voer die lisensiesleutel in'),
    (EN: 'Enter the email used for purchase:'; PL: 'Podaj adres e-mail użyty przy zakupie:'; CS: 'Zadejte e‑mail použitý při nákupu:';
     FR: 'Saisissez l’e‑mail utilisé lors de l’achat :'; DE: 'E‑Mail‑Adresse der Bestellung eingeben:'; IT: 'Inserire l’e‑mail usata per l’acquisto:';
     ES: 'Introduzca el correo usado en la compra:'; PT: 'Introduza o e‑mail usado na compra:'; AF: 'Voer die e‑posadres van die aankoop in:'),
    (EN: 'Enter licence key:'; PL: 'Wprowadź klucz licencyjny:'; CS: 'Zadejte licenční klíč:';
     FR: 'Saisir la clé de licence :'; DE: 'Lizenzschlüssel eingeben:'; IT: 'Inserire la chiave di licenza:';
     ES: 'Introducir la clave de licencia:'; PT: 'Introduzir a chave de licença:'; AF: 'Voer die lisensiesleutel in:'),
    (EN: 'Success'; PL: 'Sukces'; CS: 'Úspěch';
     FR: 'Succès'; DE: 'Erfolg'; IT: 'Successo';
     ES: 'Éxito'; PT: 'Sucesso'; AF: 'Sukses'),
    (EN: 'Licence key has been activated.'; PL: 'Klucz licencyjny został aktywowany.'; CS: 'Licenční klíč byl aktivován.';
     FR: 'La clé de licence a été activée.'; DE: 'Der Lizenzschlüssel wurde aktiviert.'; IT: 'La chiave di licenza è stata attivata.';
     ES: 'La clave de licencia ha sido activada.'; PT: 'A chave de licença foi ativada.'; AF: 'Die lisensiesleutel is geaktiveer.'),
    (EN: 'Invalid key or email!'; PL: 'Nieprawidłowy klucz lub adres e-mail!'; CS: 'Neplatný klíč nebo e‑mail!';
     FR: 'Clé ou e‑mail invalide !'; DE: 'Ungültiger Schlüssel oder E‑Mail!'; IT: 'Chiave o e‑mail non valida';
     ES: 'Clave o correo inválido'; PT: 'Chave ou e‑mail inválido!'; AF: 'Ongeldige sleutel of e‑pos!'),
    (EN: 'Trial version expired'; PL: 'Wersja testowa wygasła'; CS: 'Zkušební verze vypršela';
     FR: 'Version d’essai expirée'; DE: 'Testversion abgelaufen'; IT: 'Versione di prova scaduta';
     ES: 'Versión de prueba expirada'; PT: 'Versão de teste expirada'; AF: 'Proefweergawe het verval'),
    (EN: 'Fotografista trial version expired after 7 days.'; PL: 'Wersja testowa Fotografisty wygasła po 7 dniach.'; CS: 'Zkušební verze Fotografista vypršela po 7 dnech.';
     FR: 'La version d’essai de Fotografista a expiré après 7 jours.'; DE: 'Die Fotografista‑Testversion ist nach 7 Tagen abgelaufen.'; IT: 'La versione di prova di Fotografista è scaduta dopo 7 giorni.';
     ES: 'La versión de prueba de Fotografista expiró tras 7 días.'; PT: 'A versão de teste do Fotografista expirou após 7 dias.'; AF: 'Fotografista se proefweergawe het ná 7 dae verval.'),
    (EN: 'To continue, enter your licence key:'; PL: 'Aby kontynuować, wprowadź klucz licencyjny:'; CS: 'Pro pokračování zadejte licenční klíč:';
     FR: 'Pour continuer, saisissez votre clé de licence :'; DE: 'Zum Fortfahren geben Sie Ihren Lizenzschlüssel ein:'; IT: 'Per continuare, inserire la chiave di licenza:';
     ES: 'Para continuar, introduzca su clave de licencia:'; PT: 'Para continuar, introduza a sua chave de licença:'; AF: 'Om voort te gaan, voer jou lisensiesleutel in:'),
    (EN: 'Close program'; PL: 'Zamknij program'; CS: 'Zavřít program';
     FR: 'Fermer le programme'; DE: 'Programm schließen'; IT: 'Chiudi programma';
     ES: 'Cerrar programa'; PT: 'Fechar programa'; AF: 'Sluit program'),
    (EN: 'Enter your email address.'; PL: 'Podaj swój adres e-mail.'; CS: 'Zadejte svou e‑mailovou adresu.';
     FR: 'Saisissez votre adresse e‑mail.'; DE: 'Geben Sie Ihre E‑Mail‑Adresse ein.'; IT: 'Inserire il proprio indirizzo e‑mail.';
     ES: 'Introduzca su dirección de correo.'; PT: 'Introduza o seu endereço de e‑mail.'; AF: 'Voer jou e‑posadres in.'),
    (EN: 'Enter your licence key.'; PL: 'Podaj swój klucz licencyjny'; CS: 'Zadejte svůj licenční klíč.';
     FR: 'Saisissez votre clé de licence.'; DE: 'Geben Sie Ihren Lizenzschlüssel ein.'; IT: 'Inserire la chiave di licenza.';
     ES: 'Introduzca su clave de licencia.'; PT: 'Introduza a sua chave de licença.'; AF: 'Voer jou lisensiesleutel in.'),
    (EN: 'Batch processing...'; PL: 'Przetwarzanie wsadowe...'; CS: 'Dávkové zpracování...';
     FR: 'Traitement par lots…'; DE: 'Stapelverarbeitung...'; IT: 'Elaborazione batch...';
     ES: 'Procesamiento por lotes...'; PT: 'Processamento em lote...'; AF: 'Bondelverwerking...'),
    (EN: 'Apply a saved macro to all images in a folder'; PL: 'Stosuje zapisane makro do wszystkich obrazów w folderze'; CS: 'Použít uložené makro na všechny obrázky ve složce';
     FR: 'Appliquer un macro enregistré à toutes les images d’un dossier'; DE: 'Gespeichertes Makro auf alle Bilder im Ordner anwenden'; IT: 'Applicare una macro salvata a tutte le immagini in una cartella';
     ES: 'Aplicar un macro guardado a todas las imágenes de una carpeta'; PT: 'Aplicar uma macro guardada a todas as imagens numa pasta'; AF: 'Pas ’n gestoorde makro toe op alle beelde in ’n vouer'),
    (EN: 'Source folder:'; PL: 'Folder źródłowy:'; CS: 'Zdrojová složka:';
     FR: 'Dossier source :'; DE: 'Quellordner:'; IT: 'Cartella sorgente:';
     ES: 'Carpeta de origen:'; PT: 'Pasta de origem:'; AF: 'Bronvouer:'),
    (EN: 'Output folder:'; PL: 'Folder docelowy:'; CS: 'Výstupní složka:';
     FR: 'Dossier de sortie :'; DE: 'Zielordner:'; IT: 'Cartella di destinazione:';
     ES: 'Carpeta de destino:'; PT: 'Pasta de destino:'; AF: 'Uitvoervouer:'),
    (EN: 'Macro:'; PL: 'Makro:'; CS: 'Makro:';
     FR: 'Macro :'; DE: 'Makro:'; IT: 'Macro:';
     ES: 'Macro:'; PT: 'Macro:'; AF: 'Makro:'),
    (EN: 'Browse...'; PL: 'Wybierz...'; CS: 'Procházet...';
     FR: 'Parcourir…'; DE: 'Durchsuchen...'; IT: 'Sfoglia...';
     ES: 'Examinar...'; PT: 'Procurar...'; AF: 'Blaai...'),
    (EN: 'Start'; PL: 'Rozpocznij'; CS: 'Start';
     FR: 'Démarrer'; DE: 'Start'; IT: 'Avvia';
     ES: 'Iniciar'; PT: 'Iniciar'; AF: 'Begin'),
    (EN: 'Processing...'; PL: 'Przetwarzanie...'; CS: 'Zpracovává se...';
     FR: 'Traitement…'; DE: 'Verarbeitung...'; IT: 'Elaborazione...';
     ES: 'Procesando...'; PT: 'A processar...'; AF: 'Verwerking...'),
    (EN: 'Tilt-shift (miniature)'; PL: 'Makieta'; CS: 'Tilt-shift (miniatura)';
     FR: 'Tilt-shift (miniature)'; DE: 'Tilt-Shift (Miniatur)'; IT: 'Tilt-shift (miniatura)';
     ES: 'Tilt-shift (miniatura)'; PT: 'Tilt-shift (miniatura)'; AF: 'Kantel-skuif (miniatuur)'),
    (EN: 'Export quality'; PL: 'Jakość zapisu'; CS: 'Kvalita exportu';
     FR: 'Qualité d’exportation'; DE: 'Exportqualität'; IT: 'Qualità di esportazione';
     ES: 'Calidad de exportación'; PT: 'Qualidade de exportação'; AF: 'Uitvoergehalte'),
    (EN: 'Select source folder'; PL: 'Wybierz folder źródłowy'; CS: 'Vyberte zdrojovou složku';
     FR: 'Sélectionner le dossier source'; DE: 'Quellordner auswählen'; IT: 'Seleziona cartella sorgente';
     ES: 'Seleccionar carpeta de origen'; PT: 'Selecionar pasta de origem'; AF: 'Kies bronvouer'),
    (EN: 'Select output folder'; PL: 'Wybierz folder docelowy'; CS: 'Vyberte výstupní složku';
     FR: 'Sélectionner le dossier de sortie'; DE: 'Zielordner auswählen'; IT: 'Seleziona cartella di destinazione';
     ES: 'Seleccionar carpeta de destino'; PT: 'Selecionar pasta de destino'; AF: 'Kies uitvoervouer'),
    (EN: 'No saved macros.'; PL: 'Brak zapisanych makr.'; CS: 'Žádná uložená makra.';
     FR: 'Aucun macro enregistré.'; DE: 'Keine gespeicherten Makros.'; IT: 'Nessuna macro salvata.';
     ES: 'No hay macros guardados.'; PT: 'Nenhuma macro guardada.'; AF: 'Geen gestoorde makros nie.'),
    (EN: 'Batch processing is already running.'; PL: 'Przetwarzanie wsadowe jest już uruchomione.'; CS: 'Dávkové zpracování již běží.';
     FR: 'Le traitement par lots est déjà en cours.'; DE: 'Stapelverarbeitung läuft bereits.'; IT: 'Elaborazione batch già in esecuzione.';
     ES: 'El procesamiento por lotes ya está en ejecución.'; PT: 'O processamento em lote já está em execução.'; AF: 'Bondelverwerking loop reeds.'),
    (EN: 'Folder is empty.'; PL: 'Folder jest pusty.'; CS: 'Složka je prázdná.';
     FR: 'Dossier vide.'; DE: 'Ordner ist leer.'; IT: 'Cartella vuota.';
     ES: 'La carpeta está vacía.'; PT: 'Pasta vazia.'; AF: 'Vouer is leeg.'),
    (EN: 'No images found in source folder.'; PL: 'Nie znaleziono żadnych obrazów w folderze źródłowym.'; CS: 'Ve zdrojové složce nebyly nalezeny žádné obrázky.';
     FR: 'Aucune image trouvée dans le dossier source.'; DE: 'Keine Bilder im Quellordner gefunden.'; IT: 'Nessuna immagine trovata nella cartella sorgente.';
     ES: 'No se encontraron imágenes en la carpeta de origen.'; PT: 'Nenhuma imagem encontrada na pasta de origem.'; AF: 'Geen beelde in bronvouer gevind nie.'),
    (EN: 'Fill in all fields.'; PL: 'Wypełnij wszystkie pola.'; CS: 'Vyplňte všechna pole.';
     FR: 'Remplissez tous les champs.'; DE: 'Alle Felder ausfüllen.'; IT: 'Compilare tutti i campi.';
     ES: 'Complete todos los campos.'; PT: 'Preencha todos os campos.'; AF: 'Vul alle velde in.'),
    (EN: 'Processed'; PL: 'Przetworzono'; CS: 'Zpracováno';
     FR: 'Traitées'; DE: 'Verarbeitet'; IT: 'Elaborate';
     ES: 'Procesadas'; PT: 'Processadas'; AF: 'Verwerk'),
    (EN: 'errors'; PL: 'błędów'; CS: 'chyb';
     FR: 'erreurs'; DE: 'Fehler'; IT: 'errori';
     ES: 'errores'; PT: 'erros'; AF: 'foute'),
    (EN: 'The macro contains the "Fit to size with crop" step. When scaling is on, this step is skipped: the photos will be resized but not cropped. Continue?'; PL: 'Makro zawiera krok „Dopasowanie do rozmiaru z przycięciem”. Przy włączonym skalowaniu ten krok jest pomijany: zdjęcia zmienią rozmiar, ale nie zostaną przycięte. Kontynuować?'; CS: 'Makro obsahuje krok „Přizpůsobit velikosti s oříznutím“. Při zapnutém škálování se tento krok vynechá: fotografie změní velikost, ale neoříznou se. Pokračovat?';
     FR: 'La macro contient l’étape « Ajuster à la taille avec recadrage ». Lorsque la mise à l’échelle est activée, cette étape est ignorée : les photos seront redimensionnées, mais pas recadrées. Continuer ?'; DE: 'Das Makro enthält den Schritt „An Größe anpassen mit Zuschneiden“. Bei aktivierter Skalierung wird dieser Schritt übersprungen: Die Fotos werden in der Größe geändert, aber nicht zugeschnitten. Fortfahren?'; IT: 'La macro contiene il passaggio «Adatta alle dimensioni con ritaglio». Con il ridimensionamento attivo questo passaggio viene saltato: le foto cambieranno dimensioni, ma non saranno ritagliate. Continuare?';
     ES: 'La macro contiene el paso «Ajustar al tamaño con recorte». Con el escalado activado, este paso se omite: las fotos cambiarán de tamaño, pero no se recortarán. ¿Continuar?'; PT: 'A macro contém o passo «Ajustar ao tamanho com recorte». Com o redimensionamento ativado, este passo é ignorado: as fotografias mudam de tamanho, mas não são recortadas. Continuar?'; AF: 'Die makro bevat die stap "Pas by grootte met snoei". Wanneer skalering aan is, word hierdie stap oorgeslaan: die foto’s se grootte verander, maar hulle word nie gesnoei nie. Gaan voort?'),
    (EN: 'Scale to long edge'; PL: 'Skaluj do dłuższego boku'; CS: 'Škálovat na dlouhou hranu';
     FR: 'Échelle sur le bord long'; DE: 'Auf lange Kante skalieren'; IT: 'Scala al lato lungo';
     ES: 'Escalar al borde largo'; PT: 'Escalar para o lado longo'; AF: 'Skaleer na lang kant'),
    (EN: 'px:'; PL: 'px:'; CS: 'px:';
     FR: 'px :'; DE: 'px:'; IT: 'px:';
     ES: 'px:'; PT: 'px:'; AF: 'px:'),
    (EN: 'Do not run macro'; PL: 'Bez wykonywania makra'; CS: 'Makro nespouštět';
     FR: 'Ne pas exécuter le macro'; DE: 'Makro nicht ausführen'; IT: 'Non eseguire la macro';
     ES: 'No ejecutar el macro'; PT: 'Não executar a macro'; AF: 'Moenie die makro uitvoer nie'),
    (EN: 'Buy licence'; PL: 'Kup licencję'; CS: 'Koupit licenci';
     FR: 'Acheter une licence'; DE: 'Lizenz kaufen'; IT: 'Acquista licenza';
     ES: 'Comprar licencia'; PT: 'Comprar licença'; AF: 'Koop lisensie'),
    (EN: 'Artificial bokeh'; PL: 'Sztuczne bokeh'; CS: 'Umělé bokeh';
     FR: 'Bokeh artificiel'; DE: 'Künstliches Bokeh'; IT: 'Bokeh artificiale';
     ES: 'Bokeh artificial'; PT: 'Bokeh artificial'; AF: 'Kunsmatige bokeh'),
    (EN: 'Artistic'; PL: 'Artystyczne'; CS: 'Umělecké';
     FR: 'Artistique'; DE: 'Künstlerisch'; IT: 'Artistico';
     ES: 'Artístico'; PT: 'Artístico'; AF: 'Artistiek'),
    (EN: 'Assign ink 1'; PL: 'Przypisz farbę 1'; CS: 'Přiřadit barvu 1';
     FR: 'Attribuer l’encre 1'; DE: 'Farbe 1 zuweisen'; IT: 'Assegna inchiostro 1';
     ES: 'Asignar tinta 1'; PT: 'Atribuir tinta 1'; AF: 'Ken ink 1 toe'),
    (EN: 'Assign ink 2'; PL: 'Przypisz farbę 2'; CS: 'Přiřadit barvu 2';
     FR: 'Attribuer l’encre 2'; DE: 'Farbe 2 zuweisen'; IT: 'Assegna inchiostro 2';
     ES: 'Asignar tinta 2'; PT: 'Atribuir tinta 2'; AF: 'Ken ink 2 toe'),
    (EN: 'Assign ink 3'; PL: 'Przypisz farbę 3'; CS: 'Přiřadit barvu 3';
     FR: 'Attribuer l’encre 3'; DE: 'Farbe 3 zuweisen'; IT: 'Assegna inchiostro 3';
     ES: 'Asignar tinta 3'; PT: 'Atribuir tinta 3'; AF: 'Ken ink 3 toe'),
    (EN: 'Assign ink 4'; PL: 'Przypisz farbę 4'; CS: 'Přiřadit barvu 4';
     FR: 'Attribuer l’encre 4'; DE: 'Farbe 4 zuweisen'; IT: 'Assegna inchiostro 4';
     ES: 'Asignar tinta 4'; PT: 'Atribuir tinta 4'; AF: 'Ken ink 4 toe'),
    (EN: 'Assign ink 5'; PL: 'Przypisz farbę 5'; CS: 'Přiřadit barvu 5';
     FR: 'Attribuer l’encre 5'; DE: 'Farbe 5 zuweisen'; IT: 'Assegna inchiostro 5';
     ES: 'Asignar tinta 5'; PT: 'Atribuir tinta 5'; AF: 'Ken ink 5 toe'),
    (EN: 'Assign ink 6'; PL: 'Przypisz farbę 6'; CS: 'Přiřadit barvu 6';
     FR: 'Attribuer l’encre 6'; DE: 'Farbe 6 zuweisen'; IT: 'Assegna inchiostro 6';
     ES: 'Asignar tinta 6'; PT: 'Atribuir tinta 6'; AF: 'Ken ink 6 toe'),
    (EN: 'Incorrect development'; PL: 'Błędne wywołanie'; CS: 'Nesprávné vyvolání';
     FR: 'Développement incorrect'; DE: 'Fehlentwicklung'; IT: 'Sviluppo errato';
     ES: 'Revelado incorrecto'; PT: 'Revelação incorreta'; AF: 'Verkeerde ontwikkeling'),
    (EN: 'Blocking'; PL: 'Blokowanie'; CS: 'Blokování';
     FR: 'Blocage'; DE: 'Blockbildung'; IT: 'Blocco';
     ES: 'Bloqueo'; PT: 'Bloqueio'; AF: 'Blokkering'),
    (EN: 'Brightness before conversion (0-200):'; PL: 'Jasność przed konwersją (0–200):'; CS: 'Jas před konverzí (0-200):';
     FR: 'Luminosité avant conversion (0-200) :'; DE: 'Helligkeit vor der Umwandlung (0-200):'; IT: 'Luminosità prima della conversione (0-200):';
     ES: 'Brillo antes de la conversión (0-200):'; PT: 'Brilho antes da conversão (0-200):'; AF: 'Helderheid voor omskakeling (0-200):'),
    (EN: 'Centre X (0-100):'; PL: 'Środek X (0–100):'; CS: 'Střed X (0-100):';
     FR: 'Centre X (0-100) :'; DE: 'Mitte X (0-100):'; IT: 'Centro X (0-100):';
     ES: 'Centro X (0-100):'; PT: 'Centro X (0-100):'; AF: 'Middelpunt X (0-100):'),
    (EN: 'Centre Y (0-100):'; PL: 'Środek Y (0–100):'; CS: 'Střed Y (0-100):';
     FR: 'Centre Y (0-100) :'; DE: 'Mitte Y (0-100):'; IT: 'Centro Y (0-100):';
     ES: 'Centro Y (0-100):'; PT: 'Centro Y (0-100):'; AF: 'Middelpunt Y (0-100):'),
    (EN: 'Choose colour...'; PL: 'Wybierz kolor...'; CS: 'Vybrat barvu...';
     FR: 'Choisir une couleur…'; DE: 'Farbe wählen...'; IT: 'Scegli colore...';
     ES: 'Elegir color...'; PT: 'Escolher cor...'; AF: 'Kies kleur...'),
    (EN: 'Choose colour:'; PL: 'Wybierz kolor:'; CS: 'Vyberte barvu:';
     FR: 'Choisir une couleur :'; DE: 'Farbe wählen:'; IT: 'Scegli colore:';
     ES: 'Elegir color:'; PT: 'Escolher cor:'; AF: 'Kies kleur:'),
    (EN: 'Choose theme:'; PL: 'Wybierz motyw:'; CS: 'Vyberte motiv:';
     FR: 'Choisir le thème :'; DE: 'Design wählen:'; IT: 'Scegli tema:';
     ES: 'Elegir tema:'; PT: 'Escolher tema:'; AF: 'Kies tema:'),
    (EN: 'Choose...'; PL: 'Wybierz...'; CS: 'Vybrat...';
     FR: 'Choisir…'; DE: 'Wählen...'; IT: 'Scegli...';
     ES: 'Elegir...'; PT: 'Escolher...'; AF: 'Kies...'),
    (EN: 'CMYK error'; PL: 'Błąd CMYK'; CS: 'Chyba CMYK';
     FR: 'Erreur CMJN'; DE: 'CMYK-Fehler'; IT: 'Errore CMYK';
     ES: 'Error CMYK'; PT: 'Erro CMYK'; AF: 'CMYK-fout'),
    (EN: 'Contrast before conversion (0-10):'; PL: 'Kontrast przed konwersją (0–10):'; CS: 'Kontrast před konverzí (0-10):';
     FR: 'Contraste avant conversion (0-10) :'; DE: 'Kontrast vor der Umwandlung (0-10):'; IT: 'Contrasto prima della conversione (0-10):';
     ES: 'Contraste antes de la conversión (0-10):'; PT: 'Contraste antes da conversão (0-10):'; AF: 'Kontras voor omskakeling (0-10):'),
    (EN: 'Creating overprint'; PL: 'Tworzenie nadruku'; CS: 'Vytváření potisku';
     FR: 'Création de l’impression'; DE: 'Aufdruck erstellen'; IT: 'Creazione della stampa';
     ES: 'Creación de estampado'; PT: 'Criação de estampagem'; AF: 'Skep van opdruk'),
    (EN: 'Crosshatching'; PL: 'Kreskowanie'; CS: 'Křížové šrafování';
     FR: 'Hachures croisées'; DE: 'Kreuzschraffur'; IT: 'Tratteggio incrociato';
     ES: 'Sombreado cruzado'; PT: 'Sombreado cruzado'; AF: 'Kruisskadulyne'),
    (EN: 'Destination folder:'; PL: 'Folder docelowy:'; CS: 'Cílová složka:';
     FR: 'Dossier de destination :'; DE: 'Zielordner:'; IT: 'Cartella di destinazione:';
     ES: 'Carpeta de destino:'; PT: 'Pasta de destino:'; AF: 'Bestemmingsgids:'),
    (EN: 'Detection sensitivity (1-100):'; PL: 'Czułość detekcji (1–100):'; CS: 'Citlivost detekce (1-100):';
     FR: 'Sensibilité de détection (1-100) :'; DE: 'Erkennungsempfindlichkeit (1-100):'; IT: 'Sensibilità di rilevamento (1-100):';
     ES: 'Sensibilidad de detección (1-100):'; PT: 'Sensibilidade de deteção (1-100):'; AF: 'Opsporingsensitiwiteit (1-100):'),
    (EN: 'Dot size multiplier:'; PL: 'Mnożnik rozmiaru punktu:'; CS: 'Násobitel velikosti bodu:';
     FR: 'Multiplicateur de taille de point :'; DE: 'Punktgrößen-Multiplikator:'; IT: 'Moltiplicatore dimensione punto:';
     ES: 'Multiplicador del tamaño de punto:'; PT: 'Multiplicador do tamanho do ponto:'; AF: 'Kolgrootte-vermenigvuldiger:'),
    (EN: 'Dot sub-cell size (px):'; PL: 'Rozmiar podkomórki rastra (px):'; CS: 'Velikost podbuňky bodu (px):';
     FR: 'Taille de sous-cellule du point (px) :'; DE: 'Unterzellengröße des Punkts (px):'; IT: 'Dimensione sotto-cella del punto (px):';
     ES: 'Tamaño de subcelda del punto (px):'; PT: 'Tamanho da subcélula do ponto (px):'; AF: 'Sub-selgrootte van kol (px):'),
    (EN: 'Effect A:'; PL: 'Efekt A:'; CS: 'Efekt A:';
     FR: 'Effet A :'; DE: 'Effekt A:'; IT: 'Effetto A:';
     ES: 'Efecto A:'; PT: 'Efeito A:'; AF: 'Effek A:'),
    (EN: 'Effect B:'; PL: 'Efekt B:'; CS: 'Efekt B:';
     FR: 'Effet B :'; DE: 'Effekt B:'; IT: 'Effetto B:';
     ES: 'Efecto B:'; PT: 'Efeito B:'; AF: 'Effek B:'),
    (EN: 'Effect blending'; PL: 'Mieszanie efektów'; CS: 'Prolínání efektů';
     FR: 'Fusion des effets'; DE: 'Effektmischung'; IT: 'Fusione degli effetti';
     ES: 'Mezcla de efectos'; PT: 'Mistura de efeitos'; AF: 'Effekvermenging'),
    (EN: 'Effect strength (0-100):'; PL: 'Siła efektu (0–100):'; CS: 'Síla efektu (0-100):';
     FR: 'Intensité de l’effet (0-100) :'; DE: 'Effektstärke (0-100):'; IT: 'Intensità dell''effetto (0-100):';
     ES: 'Intensidad del efecto (0-100):'; PT: 'Intensidade do efeito (0-100):'; AF: 'Effekssterkte (0-100):'),
    (EN: 'Embossing'; PL: 'Tłoczenie'; CS: 'Reliéf';
     FR: 'Estampage'; DE: 'Prägung'; IT: 'Rilievo';
     ES: 'Repujado'; PT: 'Relevo'; AF: 'Reliëf'),
    (EN: 'Fade (0-100):'; PL: 'Zanikanie (0–100):'; CS: 'Vyblednutí (0-100):';
     FR: 'Estompage (0-100) :'; DE: 'Ausblendung (0-100):'; IT: 'Dissolvenza (0-100):';
     ES: 'Desvanecimiento (0-100):'; PT: 'Esmaecimento (0-100):'; AF: 'Verdowwing (0-100):'),
    (EN: 'Fit to size with cropping'; PL: 'Dopasowanie do rozmiaru z przycięciem'; CS: 'Přizpůsobit velikosti s oříznutím';
     FR: 'Ajuster à la taille avec recadrage'; DE: 'An Größe anpassen mit Zuschnitt'; IT: 'Adatta alle dimensioni con ritaglio';
     ES: 'Ajustar al tamaño con recorte'; PT: 'Ajustar ao tamanho com corte'; AF: 'Pas by grootte met bysnyding'),
    (EN: 'Graininess:'; PL: 'Ziarnistość:'; CS: 'Zrnitost:';
     FR: 'Granulosité :'; DE: 'Körnigkeit:'; IT: 'Granulosità:';
     ES: 'Granulosidad:'; PT: 'Granulação:'; AF: 'Korrelrigheid:'),
    (EN: 'Image information'; PL: 'Informacje o obrazie'; CS: 'Informace o obrázku';
     FR: 'Informations sur l’image'; DE: 'Bildinformationen'; IT: 'Informazioni sull''immagine';
     ES: 'Información de la imagen'; PT: 'Informação da imagem'; AF: 'Beeldinligting'),
    (EN: 'Interface font size (pt):'; PL: 'Rozmiar czcionki interfejsu (pt):'; CS: 'Velikost písma rozhraní (pt):';
     FR: 'Taille de police de l’interface (pt) :'; DE: 'Schriftgröße der Oberfläche (pt):'; IT: 'Dimensione carattere interfaccia (pt):';
     ES: 'Tamaño de fuente de la interfaz (pt):'; PT: 'Tamanho da fonte da interface (pt):'; AF: 'Lettergrootte van koppelvlak (pt):'),
    (EN: 'JPEG quality:'; PL: 'Jakość JPEG:'; CS: 'Kvalita JPEG:';
     FR: 'Qualité JPEG :'; DE: 'JPEG-Qualität:'; IT: 'Qualità JPEG:';
     ES: 'Calidad JPEG:'; PT: 'Qualidade JPEG:'; AF: 'JPEG-gehalte:'),
    (EN: 'Line angle (0-179):'; PL: 'Kąt linii (0–179):'; CS: 'Úhel čar (0-179):';
     FR: 'Angle des lignes (0-179) :'; DE: 'Linienwinkel (0-179):'; IT: 'Angolo linea (0-179):';
     ES: 'Ángulo de línea (0-179):'; PT: 'Ângulo da linha (0-179):'; AF: 'Lynhoek (0-179):'),
    (EN: 'Material:'; PL: 'Materiał:'; CS: 'Materiál:';
     FR: 'Matériau :'; DE: 'Material:'; IT: 'Materiale:';
     ES: 'Material:'; PT: 'Material:'; AF: 'Materiaal:'),
    (EN: 'Maximum line thickness (px):'; PL: 'Maksymalna grubość linii (px):'; CS: 'Maximální tloušťka čáry (px):';
     FR: 'Épaisseur de ligne maximale (px) :'; DE: 'Maximale Linienstärke (px):'; IT: 'Spessore massimo linea (px):';
     ES: 'Grosor máximo de línea (px):'; PT: 'Espessura máxima da linha (px):'; AF: 'Maksimum lyndikte (px):'),
    (EN: 'Mockup'; PL: 'Makieta'; CS: 'Maketa';
     FR: 'Maquette'; DE: 'Modell'; IT: 'Modello';
     ES: 'Maqueta'; PT: 'Maquete'; AF: 'Voorbeeldmodel'),
    (EN: 'No compression'; PL: 'Bez kompresji'; CS: 'Bez komprese';
     FR: 'Sans compression'; DE: 'Keine Komprimierung'; IT: 'Nessuna compressione';
     ES: 'Sin compresión'; PT: 'Sem compressão'; AF: 'Geen kompressie'),
    (EN: 'Oil painting'; PL: 'Obraz olejny'; CS: 'Olejomalba';
     FR: 'Peinture à l’huile'; DE: 'Ölgemälde'; IT: 'Pittura a olio';
     ES: 'Pintura al óleo'; PT: 'Pintura a óleo'; AF: 'Olieverfskildery'),
    (EN: 'Other colour...'; PL: 'Inny kolor...'; CS: 'Jiná barva...';
     FR: 'Autre couleur…'; DE: 'Andere Farbe...'; IT: 'Altro colore...';
     ES: 'Otro color...'; PT: 'Outra cor...'; AF: 'Ander kleur...'),
    (EN: 'Outline'; PL: 'Kontur'; CS: 'Obrys';
     FR: 'Contour'; DE: 'Kontur'; IT: 'Contorno';
     ES: 'Contorno'; PT: 'Contorno'; AF: 'Buitelyn'),
    (EN: 'Outline...'; PL: 'Kontur...'; CS: 'Obrys...';
     FR: 'Contour…'; DE: 'Kontur...'; IT: 'Contorno...';
     ES: 'Contorno...'; PT: 'Contorno...'; AF: 'Buitelyn...'),
    (EN: 'Palette'; PL: 'Paleta'; CS: 'Paleta';
     FR: 'Palette'; DE: 'Palette'; IT: 'Tavolozza';
     ES: 'Paleta'; PT: 'Paleta'; AF: 'Palet'),
    (EN: 'Palette:'; PL: 'Paleta:'; CS: 'Paleta:';
     FR: 'Palette :'; DE: 'Palette:'; IT: 'Tavolozza:';
     ES: 'Paleta:'; PT: 'Paleta:'; AF: 'Palet:'),
    (EN: 'Photography'; PL: 'Fotografia'; CS: 'Fotografie';
     FR: 'Photographie'; DE: 'Fotografie'; IT: 'Fotografia';
     ES: 'Fotografía'; PT: 'Fotografia'; AF: 'Fotografie'),
    (EN: 'Pixelation'; PL: 'Pikselizacja'; CS: 'Pixelizace';
     FR: 'Pixellisation'; DE: 'Verpixelung'; IT: 'Pixelizzazione';
     ES: 'Pixelado'; PT: 'Pixelização'; AF: 'Verpikselering'),
    (EN: 'Preset:'; PL: 'Gotowe ustawienia:'; CS: 'Předvolba:';
     FR: 'Préréglage :'; DE: 'Voreinstellung:'; IT: 'Preimpostazione:';
     ES: 'Preajuste:'; PT: 'Predefinição:'; AF: 'Voorinstelling:'),
    (EN: 'Raster'; PL: 'Raster'; CS: 'Rastr';
     FR: 'Trame'; DE: 'Raster'; IT: 'Retino';
     ES: 'Trama'; PT: 'Trama'; AF: 'Raster'),
    (EN: 'Restore original'; PL: 'Przywróć oryginał'; CS: 'Obnovit originál';
     FR: 'Restaurer l’original'; DE: 'Original wiederherstellen'; IT: 'Ripristina originale';
     ES: 'Restaurar original'; PT: 'Restaurar original'; AF: 'Herstel oorspronklike'),
    (EN: 'Save quality'; PL: 'Jakość zapisu'; CS: 'Kvalita uložení';
     FR: 'Qualité d’enregistrement'; DE: 'Speicherqualität'; IT: 'Qualità di salvataggio';
     ES: 'Calidad de guardado'; PT: 'Qualidade de gravação'; AF: 'Stoorgehalte'),
    (EN: 'Scale to long side, px:'; PL: 'Skaluj do dłuższego boku, px:'; CS: 'Škálovat na delší stranu, px:';
     FR: 'Redimensionner selon le côté long, px :'; DE: 'Auf lange Seite skalieren, px:'; IT: 'Scala al lato lungo, px:';
     ES: 'Escalar al lado largo, px:'; PT: 'Escalar para o lado maior, px:'; AF: 'Skaleer na lang kant, px:'),
    (EN: 'Scaling method:'; PL: 'Metoda skalowania:'; CS: 'Metoda škálování:';
     FR: 'Méthode de redimensionnement :'; DE: 'Skalierungsmethode:'; IT: 'Metodo di scalatura:';
     ES: 'Método de escalado:'; PT: 'Método de escala:'; AF: 'Skaleringsmetode:'),
    (EN: 'Scan straightening'; PL: 'Prostowanie skanu'; CS: 'Narovnání skenu';
     FR: 'Redressement du scan'; DE: 'Scan begradigen'; IT: 'Raddrizzamento della scansione';
     ES: 'Enderezado del escaneo'; PT: 'Endireitamento da digitalização'; AF: 'Skandering regmaak'),
    (EN: 'Select'; PL: 'Wybierz'; CS: 'Vybrat';
     FR: 'Sélectionner'; DE: 'Auswählen'; IT: 'Seleziona';
     ES: 'Seleccionar'; PT: 'Selecionar'; AF: 'Kies'),
    (EN: 'Shadow curve (1 = gentle, 5):'; PL: 'Krzywa cieni (1 = delikatna, 5):'; CS: 'Křivka stínů (1 = jemná, 5):';
     FR: 'Courbe des ombres (1 = douce, 5) :'; DE: 'Schattenkurve (1 = sanft, 5):'; IT: 'Curva delle ombre (1 = delicata, 5):';
     ES: 'Curva de sombras (1 = suave, 5):'; PT: 'Curva de sombras (1 = suave, 5):'; AF: 'Skaduboog (1 = sag, 5):'),
    (EN: 'Solarisation'; PL: 'Solarizacja'; CS: 'Solarizace';
     FR: 'Solarisation'; DE: 'Solarisation'; IT: 'Solarizzazione';
     ES: 'Solarización'; PT: 'Solarização'; AF: 'Solarisasie'),
    (EN: 'Stippling'; PL: 'Kropkowanie'; CS: 'Tečkování';
     FR: 'Pointillé'; DE: 'Punktierung'; IT: 'Puntinatura';
     ES: 'Punteado'; PT: 'Pontilhismo'; AF: 'Stippelwerk'),
    (EN: 'Straightening angle (-10 to +10 degrees):'; PL: 'Kąt prostowania (-10 do +10 stopni):'; CS: 'Úhel narovnání (-10 až +10 stupňů):';
     FR: 'Angle de redressement (-10 à +10 degrés) :'; DE: 'Begradigungswinkel (-10 bis +10 Grad):'; IT: 'Angolo di raddrizzamento (da -10 a +10 gradi):';
     ES: 'Ángulo de enderezado (-10 a +10 grados):'; PT: 'Ângulo de endireitamento (-10 a +10 graus):'; AF: 'Regmaakhoek (-10 tot +10 grade):'),
    (EN: 'Toner:'; PL: 'Toner:'; CS: 'Toner:';
     FR: 'Toner :'; DE: 'Toner:'; IT: 'Toner:';
     ES: 'Tóner:'; PT: 'Toner:'; AF: 'Toner:'),
    (EN: 'Vividness'; PL: 'Soczystość'; CS: 'Sytost';
     FR: 'Vivacité'; DE: 'Brillant'; IT: 'Vivacità';
     ES: 'Viveza'; PT: 'Vivacidade'; AF: 'Lewendigheid'),
    (EN: 'Without running the macro'; PL: 'Bez uruchamiania makra'; CS: 'Bez spuštění makra';
     FR: 'Sans exécuter la macro'; DE: 'Ohne Makro auszuführen'; IT: 'Senza eseguire la macro';
     ES: 'Sin ejecutar la macro'; PT: 'Sem executar a macro'; AF: 'Sonder om die makro uit te voer'),
    (EN: 'Zoom'; PL: 'Powiększenie'; CS: 'Přiblížení';
     FR: 'Zoom'; DE: 'Zoom'; IT: 'Zoom';
     ES: 'Zoom'; PT: 'Zoom'; AF: 'Zoem'),
    (EN: 'Strength (1-100):'; PL: 'Siła efektu (1–100):'; CS: 'Síla (1-100):';
     FR: 'Intensité (1-100) :'; DE: 'Stärke (1-100):'; IT: 'Intensità (1-100):';
     ES: 'Intensidad (1-100):'; PT: 'Intensidade (1-100):'; AF: 'Sterkte (1-100):'),
    (EN: 'Radius (1-100):'; PL: 'Promień (1–100):'; CS: 'Poloměr (1-100):';
     FR: 'Rayon (1-100) :'; DE: 'Radius (1-100):'; IT: 'Raggio (1-100):';
     ES: 'Radio (1-100):'; PT: 'Raio (1-100):'; AF: 'Radius (1-100):'),
    (EN: 'Band position (0-100):'; PL: 'Pozycja pasa (0–100):'; CS: 'Pozice pásu (0-100):';
     FR: 'Position de la bande (0-100) :'; DE: 'Bandposition (0-100):'; IT: 'Posizione della banda (0-100):';
     ES: 'Posición de la banda (0-100):'; PT: 'Posição da faixa (0-100):'; AF: 'Bandposisie (0-100):'),
    (EN: 'Band height (1-100):'; PL: 'Wysokość pasa (1–100):'; CS: 'Výška pásu (1-100):';
     FR: 'Hauteur de la bande (1-100) :'; DE: 'Bandhöhe (1-100):'; IT: 'Altezza della banda (1-100):';
     ES: 'Altura de la banda (1-100):'; PT: 'Altura da faixa (1-100):'; AF: 'Bandhoogte (1-100):'),
    (EN: 'Strength (0 = none, 100 = max):'; PL: 'Siła efektu (0 = brak, 100 = maks.):'; CS: 'Síla (0 = žádná, 100 = max):';
     FR: 'Intensité (0 = aucune, 100 = max) :'; DE: 'Stärke (0 = keine, 100 = max):'; IT: 'Intensità (0 = nessuna, 100 = max):';
     ES: 'Intensidad (0 = ninguna, 100 = máx):'; PT: 'Intensidade (0 = nenhuma, 100 = máx.):'; AF: 'Sterkte (0 = geen, 100 = maks.):'),
    (EN: 'Contrast (0 = none, 100):'; PL: 'Kontrast (0 = brak, 100):'; CS: 'Kontrast (0 = žádný, 100):';
     FR: 'Contraste (0 = aucun, 100) :'; DE: 'Kontrast (0 = keiner, 100):'; IT: 'Contrasto (0 = nessuno, 100):';
     ES: 'Contraste (0 = ninguno, 100):'; PT: 'Contraste (0 = nenhum, 100):'; AF: 'Kontras (0 = geen, 100):'),
    (EN: 'Brush radius (1-10):'; PL: 'Promień pędzla (1–10):'; CS: 'Poloměr štětce (1-10):';
     FR: 'Rayon du pinceau (1-10) :'; DE: 'Pinselradius (1-10):'; IT: 'Raggio pennello (1-10):';
     ES: 'Radio del pincel (1-10):'; PT: 'Raio do pincel (1-10):'; AF: 'Kwasradius (1-10):'),
    (EN: 'Glow radius (1-20):'; PL: 'Promień poświaty (1–20):'; CS: 'Poloměr záře (1-20):';
     FR: 'Rayon de la lueur (1-20) :'; DE: 'Leuchtradius (1-20):'; IT: 'Raggio bagliore (1-20):';
     ES: 'Radio del resplandor (1-20):'; PT: 'Raio do brilho (1-20):'; AF: 'Gloedradius (1-20):'),
    (EN: 'Line jitter (0-100):'; PL: 'Drżenie linii (0–100):'; CS: 'Chvění čar (0-100):';
     FR: 'Tremblement des lignes (0-100) :'; DE: 'Linienzittern (0-100):'; IT: 'Tremolio delle linee (0-100):';
     ES: 'Vibración de línea (0-100):'; PT: 'Tremor da linha (0-100):'; AF: 'Lynwewiging (0-100):'),
    (EN: 'Noise (0-100):'; PL: 'Szum (0–100):'; CS: 'Šum (0-100):';
     FR: 'Bruit (0-100) :'; DE: 'Rauschen (0-100):'; IT: 'Rumore (0-100):';
     ES: 'Ruido (0-100):'; PT: 'Ruído (0-100):'; AF: 'Ruis (0-100):'),
    (EN: 'CRT effect (0-100):'; PL: 'Efekt kineskopu (0–100):'; CS: 'Efekt CRT (0-100):';
     FR: 'Effet CRT (0-100) :'; DE: 'CRT-Effekt (0-100):'; IT: 'Effetto CRT (0-100):';
     ES: 'Efecto CRT (0-100):'; PT: 'Efeito CRT (0-100):'; AF: 'CRT-effek (0-100):'),
    (EN: 'Block loss (0-100):'; PL: 'Utrata bloków (0–100):'; CS: 'Blokové ztráty (0-100):';
     FR: 'Perte de blocs (0-100) :'; DE: 'Blockverlust (0-100):'; IT: 'Perdita a blocchi (0-100):';
     ES: 'Pérdida de bloques (0-100):'; PT: 'Perda de blocos (0-100):'; AF: 'Blokverlies (0-100):'),
    (EN: 'Horizontal band shifts (0-100):'; PL: 'Przesunięcia pasm poziomych (0–100):'; CS: 'Vodorovné posuny pásů (0-100):';
     FR: 'Décalages horizontaux des bandes (0-100) :'; DE: 'Horizontale Bandverschiebungen (0-100):'; IT: 'Spostamenti orizzontali delle bande (0-100):';
     ES: 'Desplazamientos horizontales de banda (0-100):'; PT: 'Deslocamentos horizontais de faixa (0-100):'; AF: 'Horisontale bandverskuiwings (0-100):'),
    (EN: 'RGB channel shift (0-30):'; PL: 'Przesunięcie kanałów RGB (0–30):'; CS: 'Posun kanálů RGB (0-30):';
     FR: 'Décalage des canaux RVB (0-30) :'; DE: 'RGB-Kanalverschiebung (0-30):'; IT: 'Spostamento canali RGB (0-30):';
     ES: 'Desplazamiento de canales RGB (0-30):'; PT: 'Deslocamento de canais RGB (0-30):'; AF: 'RGB-kanaalverskuiwing (0-30):'),
    (EN: '4. Screen print'; PL: '4. Sitodruk'; CS: '4. Sítotisk';
     FR: '4. Sérigraphie'; DE: '4. Siebdruck'; IT: '4. Serigrafia';
     ES: '4. Serigrafía'; PT: '4. Serigrafia'; AF: '4. Skermdruk'),
    (EN: 'Professional graphics editor'; PL: 'Profesjonalny edytor grafik'; CS: 'Profesionální grafický editor';
     FR: 'Éditeur graphique professionnel'; DE: 'Professioneller Grafik-Editor'; IT: 'Editor grafico professionale';
     ES: 'Editor gráfico profesional'; PT: 'Editor gráfico profissional'; AF: 'Professionele grafiese redigeerder'),
    (EN: 'Architecture: 100% native (VCL / Object Pascal)'; PL: 'Architektura: 100% natywna (VCL / Object Pascal)'; CS: 'Architektura: 100% nativní (VCL / Object Pascal)';
     FR: 'Architecture : 100 % native (VCL / Object Pascal)'; DE: 'Architektur: 100 % nativ (VCL / Object Pascal)'; IT: 'Architettura: 100% nativa (VCL / Object Pascal)';
     ES: 'Arquitectura: 100% nativa (VCL / Object Pascal)'; PT: 'Arquitetura: 100% nativa (VCL / Object Pascal)'; AF: 'Argitektuur: 100% inheems (VCL / Object Pascal)'),
    (EN: 'Performance: direct access to the rendering pipeline'; PL: 'Wydajność: bezpośredni dostęp do potoku renderowania'; CS: 'Výkon: přímý přístup k renderovacímu řetězci';
     FR: 'Performances : accès direct au pipeline de rendu'; DE: 'Leistung: direkter Zugriff auf die Rendering-Pipeline'; IT: 'Prestazioni: accesso diretto alla pipeline di rendering';
     ES: 'Rendimiento: acceso directo a la canalización de renderizado'; PT: 'Desempenho: acesso direto ao pipeline de renderização'; AF: 'Werkverrigting: direkte toegang tot die renderpypleiding'),
    (EN: 'Environment: independent of x86/x64 runtime'; PL: 'Środowisko: niezależne od runtime x86/x64'; CS: 'Prostředí: nezávislé na běhovém prostředí x86/x64';
     FR: 'Environnement : indépendant du runtime x86/x64'; DE: 'Umgebung: unabhängig von der Laufzeit x86/x64'; IT: 'Ambiente: indipendente dal runtime x86/x64';
     ES: 'Entorno: independiente del runtime x86/x64'; PT: 'Ambiente: independente do runtime x86/x64'; AF: 'Omgewing: onafhanklik van die x86/x64-runtime'),
    (EN: 'High-performance desktop application'; PL: 'Wysokowydajna aplikacja desktopowa'; CS: 'Vysoce výkonná desktopová aplikace';
     FR: 'Application de bureau haute performance'; DE: 'Hochleistungs-Desktop-Anwendung'; IT: 'Applicazione desktop ad alte prestazioni';
     ES: 'Aplicación de escritorio de alto rendimiento'; PT: 'Aplicação de desktop de alto desempenho'; AF: 'Hoëprestasie-tafelrekenaartoepassing'),
    (EN: 'without the overhead of web frameworks.'; PL: 'bez narzutu frameworków webowych.'; CS: 'bez zatížení webovými frameworky.';
     FR: 'sans le poids des frameworks web.'; DE: 'ohne den Overhead von Web-Frameworks.'; IT: 'senza il peso dei framework web.';
     ES: 'sin la carga de los frameworks web.'; PT: 'sem o peso dos frameworks web.'; AF: 'sonder die las van webraamwerke.'),
    (EN: 'Relief'; PL: 'Płaskorzeźba'; CS: 'Basreliéf';
     FR: 'Relief'; DE: 'Relief'; IT: 'Bassorilievo';
     ES: 'Bajo relieve'; PT: 'Baixo-relevo'; AF: 'Bas-reliëf'),
    (EN: 'Fake bokeh'; PL: 'Sztuczne bokeh'; CS: 'Falešný bokeh';
     FR: 'Faux bokeh'; DE: 'Künstliches Bokeh'; IT: 'Falso bokeh';
     ES: 'Bokeh falso'; PT: 'Bokeh falso'; AF: 'Vals bokeh'),
    (EN: 'Manage macros'; PL: 'Zarządzanie makrami'; CS: 'Spravovat makra';
     FR: 'Gérer les macros'; DE: 'Makros verwalten'; IT: 'Gestisci macro';
     ES: 'Administrar macros'; PT: 'Gerir macros'; AF: 'Bestuur makro''s'),
    (EN: 'Multicolour screen print'; PL: 'Sitodruk wielobarwny'; CS: 'Vícebarevný sítotisk';
     FR: 'Sérigraphie multicolore'; DE: 'Mehrfarbiger Siebdruck'; IT: 'Serigrafia multicolore';
     ES: 'Serigrafía multicolor'; PT: 'Serigrafia multicolor'; AF: 'Veelkleurige sifdruk'),
    (EN: 'Wave density'; PL: 'Gęstość fali'; CS: 'Hustota vlny';
     FR: 'Densité de l’onde'; DE: 'Wellendichte'; IT: 'Densità dell''onda';
     ES: 'Densidad de onda'; PT: 'Densidade da onda'; AF: 'Golfdigtheid'),
    (EN: 'The benchmark will test the speed of 12 graphics operations.'; PL: 'Test wydajności sprawdzi szybkość 12 operacji graficznych.'; CS: 'Test výkonu změří rychlost 12 grafických operací.';
     FR: 'Le test de performances mesurera la vitesse de 12 opérations graphiques.'; DE: 'Der Leistungstest prüft die Geschwindigkeit von 12 Grafikoperationen.'; IT: 'Il test delle prestazioni misurerà la velocità di 12 operazioni grafiche.';
     ES: 'La prueba de rendimiento medirá la velocidad de 12 operaciones gráficas.'; PT: 'O teste de desempenho medirá a velocidade de 12 operações gráficas.'; AF: 'Die werkverrigtingstoets sal die spoed van 12 grafiese bewerkings meet.'),
    (EN: 'Duration: from about a dozen seconds to several minutes, depending on image resolution and processor speed.'; PL: 'Czas trwania: od kilkunastu sekund do kilku minut — zależy od rozdzielczości obrazka i mocy procesora.'; CS: 'Délka trvání: od desítek sekund do několika minut — závisí na rozlišení obrázku a výkonu procesoru.';
     FR: 'Durée : d’une dizaine de secondes à plusieurs minutes — selon la résolution de l’image et la puissance du processeur.'; DE: 'Dauer: von etwa zehn Sekunden bis zu einigen Minuten — abhängig von Bildauflösung und Prozessorleistung.'; IT: 'Durata: da una decina di secondi a diversi minuti — a seconda della risoluzione dell''immagine e della potenza del processore.';
     ES: 'Duración: de unos diez segundos a varios minutos — según la resolución de la imagen y la potencia del procesador.'; PT: 'Duração: de cerca de dez segundos a vários minutos — dependendo da resolução da imagem e da potência do processador.'; AF: 'Duur: van ongeveer tien sekondes tot etlike minute — afhangende van beeldresolusie en verwerkerspoed.'),
    (EN: '(new)'; PL: '(nowy)'; CS: '(nový)';
     FR: '(nouveau)'; DE: '(neu)'; IT: '(nuovo)';
     ES: '(nuevo)'; PT: '(novo)'; AF: '(nuut)'),
    (EN: 'Name'; PL: 'Nazwa'; CS: 'Název';
     FR: 'Nom'; DE: 'Name'; IT: 'Nome';
     ES: 'Nombre'; PT: 'Nome'; AF: 'Naam'),
    (EN: 'Format'; PL: 'Format'; CS: 'Formát';
     FR: 'Format'; DE: 'Format'; IT: 'Formato';
     ES: 'Formato'; PT: 'Formato'; AF: 'Formaat'),
    (EN: 'Width'; PL: 'Szerokość'; CS: 'Šířka';
     FR: 'Largeur'; DE: 'Breite'; IT: 'Larghezza';
     ES: 'Ancho'; PT: 'Largura'; AF: 'Breedte'),
    (EN: 'Height'; PL: 'Wysokość'; CS: 'Výška';
     FR: 'Hauteur'; DE: 'Höhe'; IT: 'Altezza';
     ES: 'Alto'; PT: 'Altura'; AF: 'Hoogte'),
    (EN: 'Resolution X'; PL: 'Rozdzielczość X'; CS: 'Rozlišení X';
     FR: 'Résolution X'; DE: 'Auflösung X'; IT: 'Risoluzione X';
     ES: 'Resolución X'; PT: 'Resolução X'; AF: 'Resolusie X'),
    (EN: 'Resolution Y'; PL: 'Rozdzielczość Y'; CS: 'Rozlišení Y';
     FR: 'Résolution Y'; DE: 'Auflösung Y'; IT: 'Risoluzione Y';
     ES: 'Resolución Y'; PT: 'Resolução Y'; AF: 'Resolusie Y'),
    (EN: 'EXIF (%d properties)'; PL: 'EXIF (%d właściwości)'; CS: 'EXIF (%d vlastností)';
     FR: 'EXIF (%d propriétés)'; DE: 'EXIF (%d Eigenschaften)'; IT: 'EXIF (%d proprietà)';
     ES: 'EXIF (%d propiedades)'; PT: 'EXIF (%d propriedades)'; AF: 'EXIF (%d eienskappe)'),
    (EN: 'Could not open the file to read metadata.'; PL: 'Nie można otworzyć pliku do odczytu metadanych.'; CS: 'Nelze otevřít soubor pro čtení metadat.';
     FR: 'Impossible d’ouvrir le fichier pour lire les métadonnées.'; DE: 'Die Datei kann nicht zum Lesen der Metadaten geöffnet werden.'; IT: 'Impossibile aprire il file per leggere i metadati.';
     ES: 'No se pudo abrir el archivo para leer los metadatos.'; PT: 'Não foi possível abrir o ficheiro para ler os metadados.'; AF: 'Kon nie die lêer oopmaak om metadata te lees nie.'),
    (EN: 'Colour 2 (highlights)'; PL: 'Kolor 2 (światła)'; CS: 'Barva 2 (světla)';
     FR: 'Couleur 2 (hautes lumières)'; DE: 'Farbe 2 (Lichter)'; IT: 'Colore 2 (alte luci)';
     ES: 'Color 2 (altas luces)'; PT: 'Cor 2 (altas luzes)'; AF: 'Kleur 2 (hoogtepunte)'),
    (EN: 'WB 1.x palette'; PL: 'Paleta WB 1.x'; CS: 'Paleta WB 1.x';
     FR: 'Palette WB 1.x'; DE: 'WB-1.x-Palette'; IT: 'Palette WB 1.x';
     ES: 'Paleta WB 1.x'; PT: 'Paleta WB 1.x'; AF: 'WB 1.x-palet'),
    (EN: 'WB 2.x/3.x palette'; PL: 'Paleta WB 2.x/3.x'; CS: 'Paleta WB 2.x/3.x';
     FR: 'Palette WB 2.x/3.x'; DE: 'WB-2.x/3.x-Palette'; IT: 'Palette WB 2.x/3.x';
     ES: 'Paleta WB 2.x/3.x'; PT: 'Paleta WB 2.x/3.x'; AF: 'WB 2.x/3.x-palet'),
    (EN: 'OCS 32 palette'; PL: 'Paleta OCS 32'; CS: 'Paleta OCS 32';
     FR: 'Palette OCS 32'; DE: 'OCS-32-Palette'; IT: 'Palette OCS 32';
     ES: 'Paleta OCS 32'; PT: 'Paleta OCS 32'; AF: 'OCS 32-palet'),
    (EN: 'EHB 64 palette'; PL: 'Paleta EHB 64'; CS: 'Paleta EHB 64';
     FR: 'Palette EHB 64'; DE: 'EHB-64-Palette'; IT: 'Palette EHB 64';
     ES: 'Paleta EHB 64'; PT: 'Paleta EHB 64'; AF: 'EHB 64-palet'),
    (EN: 'AGA 256 palette'; PL: 'Paleta AGA 256'; CS: 'Paleta AGA 256';
     FR: 'Palette AGA 256'; DE: 'AGA-256-Palette'; IT: 'Palette AGA 256';
     ES: 'Paleta AGA 256'; PT: 'Paleta AGA 256'; AF: 'AGA 256-palet'),
    (EN: 'Workbench 256 palette'; PL: 'Paleta Workbench 256'; CS: 'Paleta Workbench 256';
     FR: 'Palette Workbench 256'; DE: 'Workbench-256-Palette'; IT: 'Palette Workbench 256';
     ES: 'Paleta Workbench 256'; PT: 'Paleta Workbench 256'; AF: 'Workbench 256-palet'),
    (EN: 'MagicWB palette'; PL: 'Paleta MagicWB'; CS: 'Paleta MagicWB';
     FR: 'Palette MagicWB'; DE: 'MagicWB-Palette'; IT: 'Palette MagicWB';
     ES: 'Paleta MagicWB'; PT: 'Paleta MagicWB'; AF: 'MagicWB-palet'),
    (EN: 'Tiling'; PL: 'Kafelkowanie'; CS: 'Dlaždice';
     FR: 'Mosaïque'; DE: 'Kacheln'; IT: 'Affiancamento';
     ES: 'Mosaico'; PT: 'Mosaico'; AF: 'Teëling'),
    (EN: 'Ink palette'; PL: 'Paleta farb'; CS: 'Paleta tiskových barev';
     FR: 'Palette d’encres'; DE: 'Druckfarbenpalette'; IT: 'Tavolozza di inchiostri';
     ES: 'Paleta de tintas'; PT: 'Paleta de tintas'; AF: 'Inkpalet'),
    (EN: 'Amiga background'; PL: 'Tło Amiga'; CS: 'Pozadí Amiga';
     FR: 'Arrière-plan Amiga'; DE: 'Amiga-Hintergrund'; IT: 'Sfondo Amiga';
     ES: 'Fondo Amiga'; PT: 'Fundo Amiga'; AF: 'Amiga-agtergrond'),
    (EN: 'Amiga background (stretched, MagicWB)'; PL: 'Tło Amiga (rozciągnięte, MagicWB)'; CS: 'Pozadí Amiga (roztažené, MagicWB)';
     FR: 'Arrière-plan Amiga (étiré, MagicWB)'; DE: 'Amiga-Hintergrund (gestreckt, MagicWB)'; IT: 'Sfondo Amiga (allungato, MagicWB)';
     ES: 'Fondo Amiga (estirado, MagicWB)'; PT: 'Fundo Amiga (esticado, MagicWB)'; AF: 'Amiga-agtergrond (gerek, MagicWB)'),
    (EN: 'Glow'; PL: 'Blask'; CS: 'Záře';
     FR: 'Lueur'; DE: 'Glühen'; IT: 'Bagliore';
     ES: 'Resplandor'; PT: 'Brilho difuso'; AF: 'Gloed'),
    (EN: 'Glitch'; PL: 'Glitch'; CS: 'Závada';
     FR: 'Défauts'; DE: 'Glitch'; IT: 'Glitch';
     ES: 'Fallo'; PT: 'Falha'; AF: 'Fout'),
    (EN: 'Copper'; PL: 'Copper'; CS: 'Copper';
     FR: 'Copper'; DE: 'Copper'; IT: 'Copper';
     ES: 'Copper'; PT: 'Copper'; AF: 'Copper'),
    (EN: 'Agony (gradient)'; PL: 'Agony (gradient)'; CS: 'Agony (přechod)';
     FR: 'Agony (dégradé)'; DE: 'Agony (Verlauf)'; IT: 'Agony (gradiente)';
     ES: 'Agony (degradado)'; PT: 'Agony (gradiente)'; AF: 'Agony (gradiënt)'),
    (EN: 'NES - Nestopia'; PL: 'NES — Nestopia'; CS: 'NES - Nestopia';
     FR: 'NES - Nestopia'; DE: 'NES - Nestopia'; IT: 'NES - Nestopia';
     ES: 'NES - Nestopia'; PT: 'NES - Nestopia'; AF: 'NES - Nestopia'),
    (EN: 'Unsupported step: '; PL: 'Nieobsługiwany krok: '; CS: 'Nepodporovaný krok: ';
     FR: 'Étape non prise en charge : '; DE: 'Nicht unterstützter Schritt: '; IT: 'Passaggio non supportato: ';
     ES: 'Paso no admitido: '; PT: 'Etapa não suportada: '; AF: 'Nie-ondersteunde stap: '),
    (EN: 'Cannot compare - image was not opened from a file.'; PL: 'Nie można porównać — obraz nie został otwarty z pliku.'; CS: 'Nelze porovnat - obrázek nebyl otevřen ze souboru.';
     FR: 'Comparaison impossible - l’image n’a pas été ouverte depuis un fichier.'; DE: 'Vergleich nicht möglich - das Bild wurde nicht aus einer Datei geöffnet.'; IT: 'Confronto impossibile - l''immagine non è stata aperta da un file.';
     ES: 'No se puede comparar - la imagen no se abrió desde un archivo.'; PT: 'Não é possível comparar - a imagem não foi aberta a partir de um ficheiro.'; AF: 'Kan nie vergelyk nie - die beeld is nie vanaf ''n lêer geopen nie.'),
    (EN: 'File does not exist:'; PL: 'Plik nie istnieje:'; CS: 'Soubor neexistuje:';
     FR: 'Le fichier n’existe pas :'; DE: 'Die Datei existiert nicht:'; IT: 'Il file non esiste:';
     ES: 'El archivo no existe:'; PT: 'O ficheiro não existe:'; AF: 'Die lêer bestaan nie:'),
    (EN: 'Source file not found on disk to restore the original.'; PL: 'Brak pliku źródłowego na dysku do przywrócenia oryginału.'; CS: 'Zdrojový soubor pro obnovení originálu nebyl nalezen na disku.';
     FR: 'Fichier source introuvable sur le disque pour restaurer l’original.'; DE: 'Quelldatei zum Wiederherstellen des Originals nicht gefunden.'; IT: 'File sorgente non trovato sul disco per ripristinare l''originale.';
     ES: 'No se encontró el archivo de origen en el disco para restaurar el original.'; PT: 'Ficheiro de origem não encontrado no disco para repor o original.'; AF: 'Bronlêer nie op skyf gevind om die oorspronklike te herstel nie.'),
    (EN: 'Open an image first.'; PL: 'Najpierw otwórz obraz.'; CS: 'Nejprve otevřete obrázek.';
     FR: 'Ouvrez d’abord une image.'; DE: 'Öffnen Sie zuerst ein Bild.'; IT: 'Aprire prima un''immagine.';
     ES: 'Abra primero una imagen.'; PT: 'Abra primeiro uma imagem.'; AF: 'Maak eers ''n beeld oop.'),
    (EN: 'Macro is empty - not saved.'; PL: 'Makro jest puste — nie zapisano.'; CS: 'Makro je prázdné - neuloženo.';
     FR: 'La macro est vide - non enregistrée.'; DE: 'Makro ist leer - nicht gespeichert.'; IT: 'La macro è vuota - non salvata.';
     ES: 'La macro está vacía - no guardada.'; PT: 'A macro está vazia - não guardada.'; AF: 'Makro is leeg - nie gestoor nie.'),
    (EN: 'Macro name'; PL: 'Nazwa makra'; CS: 'Název makra';
     FR: 'Nom de la macro'; DE: 'Name des Makros'; IT: 'Nome della macro';
     ES: 'Nombre de la macro'; PT: 'Nome da macro'; AF: 'Naam van die makro'),
    (EN: 'Enter macro name:'; PL: 'Podaj nazwę makra:'; CS: 'Zadejte název makra:';
     FR: 'Entrez le nom de la macro :'; DE: 'Geben Sie den Namen des Makros ein:'; IT: 'Inserire il nome della macro:';
     ES: 'Introduzca el nombre de la macro:'; PT: 'Introduza o nome da macro:'; AF: 'Voer die naam van die makro in:'),
    (EN: 'Cancelled - macro was not saved.'; PL: 'Anulowano — makro nie zostało zapisane.'; CS: 'Zrušeno - makro nebylo uloženo.';
     FR: 'Annulé - la macro n’a pas été enregistrée.'; DE: 'Abgebrochen - Makro wurde nicht gespeichert.'; IT: 'Annullato - la macro non è stata salvata.';
     ES: 'Cancelado - la macro no se guardó.'; PT: 'Cancelado - a macro não foi guardada.'; AF: 'Gekanselleer - makro is nie gestoor nie.'),
    (EN: 'No images in the source folder.'; PL: 'Brak obrazów w folderze źródłowym.'; CS: 'Ve zdrojové složce nejsou žádné obrázky.';
     FR: 'Aucune image dans le dossier source.'; DE: 'Keine Bilder im Quellordner.'; IT: 'Nessuna immagine nella cartella di origine.';
     ES: 'No hay imágenes en la carpeta de origen.'; PT: 'Não há imagens na pasta de origem.'; AF: 'Geen beelde in die bronserver nie.'),
    (EN: 'New macro name:'; PL: 'Nowa nazwa makra:'; CS: 'Nový název makra:';
     FR: 'Nouveau nom de la macro :'; DE: 'Neuer Name des Makros:'; IT: 'Nuovo nome della macro:';
     ES: 'Nuevo nombre de la macro:'; PT: 'Novo nome da macro:'; AF: 'Nuwe naam van die makro:'),
    (EN: 'Delete macro "%s"?'; PL: 'Usunąć makro „%s”?'; CS: 'Smazat makro „%s“?';
     FR: 'Supprimer la macro « %s » ?'; DE: 'Makro „%s“ löschen?'; IT: 'Eliminare la macro «%s»?';
     ES: '¿Eliminar la macro «%s»?'; PT: 'Eliminar a macro «%s»?'; AF: 'Makro "%s" uitvee?'),
    (EN: 'Delete step "%s"?'; PL: 'Usunąć krok „%s”?'; CS: 'Smazat krok „%s“?';
     FR: 'Supprimer l’étape « %s » ?'; DE: 'Schritt „%s“ löschen?'; IT: 'Eliminare il passaggio «%s»?';
     ES: '¿Eliminar el paso «%s»?'; PT: 'Eliminar o passo «%s»?'; AF: 'Stap "%s" uitvee?'),
    (EN: 'No image to process.'; PL: 'Brak obrazu do przetworzenia.'; CS: 'Žádný obrázek ke zpracování.';
     FR: 'Aucune image à traiter.'; DE: 'Kein Bild zum Verarbeiten.'; IT: 'Nessuna immagine da elaborare.';
     ES: 'No hay ninguna imagen que procesar.'; PT: 'Não há nenhuma imagem para processar.'; AF: 'Geen beeld om te verwerk nie.'),
    (EN: 'Load an image before running the performance test.'; PL: 'Załaduj obraz przed wykonaniem testu wydajności.'; CS: 'Před spuštěním testu výkonu načtěte obrázek.';
     FR: 'Chargez une image avant de lancer le test de performance.'; DE: 'Laden Sie vor dem Leistungstest ein Bild.'; IT: 'Caricare un''immagine prima di eseguire il test delle prestazioni.';
     ES: 'Cargue una imagen antes de ejecutar la prueba de rendimiento.'; PT: 'Carregue uma imagem antes de executar o teste de desempenho.'; AF: 'Laai ''n beeld voor die prestasietoets uitgevoer word.'),
    (EN: 'Cannot load image:'; PL: 'Nie można załadować obrazu:'; CS: 'Nelze načíst obrázek:';
     FR: 'Impossible de charger l’image :'; DE: 'Bild kann nicht geladen werden:'; IT: 'Impossibile caricare l''immagine:';
     ES: 'No se puede cargar la imagen:'; PT: 'Não é possível carregar a imagem:'; AF: 'Kan nie die beeld laai nie:'),
    (EN: 'Add "%s" to macro?'; PL: 'Dodać „%s” do makra?'; CS: 'Přidat „%s“ do makra?';
     FR: 'Ajouter « %s » à la macro ?'; DE: '„%s“ zum Makro hinzufügen?'; IT: 'Aggiungere «%s» alla macro?';
     ES: '¿Añadir «%s» a la macro?'; PT: 'Adicionar «%s» à macro?'; AF: 'Voeg "%s" by die makro?'),
    (EN: 'File "%s" already exists.'; PL: 'Plik „%s” już istnieje.'; CS: 'Soubor „%s“ již existuje.';
     FR: 'Le fichier « %s » existe déjà.'; DE: 'Die Datei „%s“ existiert bereits.'; IT: 'Il file «%s» esiste già.';
     ES: 'El archivo «%s» ya existe.'; PT: 'O ficheiro «%s» já existe.'; AF: 'Die lêer "%s" bestaan reeds.'),
    (EN: 'Overwrite?'; PL: 'Nadpisać?'; CS: 'Přepsat?';
     FR: 'Remplacer ?'; DE: 'Überschreiben?'; IT: 'Sovrascrivere?';
     ES: '¿Sobrescribir?'; PT: 'Sobrescrever?'; AF: 'Oorskryf?'),
    (EN: 'Export comparison'; PL: 'Eksport porównania'; CS: 'Export srovnání';
     FR: 'Exporter la comparaison'; DE: 'Vergleich exportieren'; IT: 'Esporta confronto';
     ES: 'Exportar comparación'; PT: 'Exportar comparação'; AF: 'Vergelyking uitvoer'),
    (EN: 'Image: current image (%d x %d)'; PL: 'Obraz: aktualny obraz (%d x %d)'; CS: 'Obrázek: aktuální obrázek (%d x %d)';
     FR: 'Image : image actuelle (%d x %d)'; DE: 'Bild: aktuelles Bild (%d x %d)'; IT: 'Immagine: immagine corrente (%d x %d)';
     ES: 'Imagen: imagen actual (%d x %d)'; PT: 'Imagem: imagem atual (%d x %d)'; AF: 'Beeld: huidige beeld (%d x %d)'),
    (EN: '  Test time: %s'; PL: '  Czas testu: %s'; CS: '  Čas testu: %s';
     FR: '  Temps de test : %s'; DE: '  Testzeit: %s'; IT: '  Tempo del test: %s';
     ES: '  Tiempo de prueba: %s'; PT: '  Tempo do teste: %s'; AF: '  Toetstyd: %s'),
    (EN: '  The heaviest challenge was: %s'; PL: '  Najcięższym wyzwaniem okazał się: %s'; CS: '  Nejnáročnějším úkolem byl: %s';
     FR: '  Le défi le plus lourd a été : %s'; DE: '  Die größte Herausforderung war: %s'; IT: '  La sfida più pesante è stata: %s';
     ES: '  El reto más difícil fue: %s'; PT: '  O desafio mais pesado foi: %s'; AF: '  Die swaarste uitdaging was: %s'),
    (EN: 'Cyan + Magenta'; PL: 'Cyjan + Magenta'; CS: 'Azurová + Purpurová';
     FR: 'Cyan + Magenta'; DE: 'Cyan + Magenta'; IT: 'Ciano + Magenta';
     ES: 'Cian + Magenta'; PT: 'Ciano + Magenta'; AF: 'Siaan + Magenta'),
    (EN: 'Cyan + Yellow'; PL: 'Cyjan + Żółty'; CS: 'Azurová + Žlutá';
     FR: 'Cyan + Jaune'; DE: 'Cyan + Gelb'; IT: 'Ciano + Giallo';
     ES: 'Cian + Amarillo'; PT: 'Ciano + Amarelo'; AF: 'Siaan + Geel'),
    (EN: 'Black + Cyan'; PL: 'Czarny + Cyjan'; CS: 'Černá + Azurová';
     FR: 'Noir + Cyan'; DE: 'Schwarz + Cyan'; IT: 'Nero + Ciano';
     ES: 'Negro + Cian'; PT: 'Preto + Ciano'; AF: 'Swart + Siaan'),
    (EN: 'Magenta + Yellow'; PL: 'Magenta + Żółty'; CS: 'Purpurová + Žlutá';
     FR: 'Magenta + Jaune'; DE: 'Magenta + Gelb'; IT: 'Magenta + Giallo';
     ES: 'Magenta + Amarillo'; PT: 'Magenta + Amarelo'; AF: 'Magenta + Geel'),
    (EN: 'Black + Magenta'; PL: 'Czarny + Magenta'; CS: 'Černá + Purpurová';
     FR: 'Noir + Magenta'; DE: 'Schwarz + Magenta'; IT: 'Nero + Magenta';
     ES: 'Negro + Magenta'; PT: 'Preto + Magenta'; AF: 'Swart + Magenta'),
    (EN: 'Cyan + Magenta + Yellow'; PL: 'Cyjan + Magenta + Żółty'; CS: 'Azurová + Purpurová + Žlutá';
     FR: 'Cyan + Magenta + Jaune'; DE: 'Cyan + Magenta + Gelb'; IT: 'Ciano + Magenta + Giallo';
     ES: 'Cian + Magenta + Amarillo'; PT: 'Ciano + Magenta + Amarelo'; AF: 'Siaan + Magenta + Geel'),
    (EN: 'Black + Cyan + Magenta'; PL: 'Czarny + Cyjan + Magenta'; CS: 'Černá + Azurová + Purpurová';
     FR: 'Noir + Cyan + Magenta'; DE: 'Schwarz + Cyan + Magenta'; IT: 'Nero + Ciano + Magenta';
     ES: 'Negro + Cian + Magenta'; PT: 'Preto + Ciano + Magenta'; AF: 'Swart + Siaan + Magenta'),
    (EN: 'Black + Cyan + Yellow'; PL: 'Czarny + Cyjan + Żółty'; CS: 'Černá + Azurová + Žlutá';
     FR: 'Noir + Cyan + Jaune'; DE: 'Schwarz + Cyan + Gelb'; IT: 'Nero + Ciano + Giallo';
     ES: 'Negro + Cian + Amarillo'; PT: 'Preto + Ciano + Amarelo'; AF: 'Swart + Siaan + Geel'),
    (EN: 'Black + Magenta + Yellow'; PL: 'Czarny + Magenta + Żółty'; CS: 'Černá + Purpurová + Žlutá';
     FR: 'Noir + Magenta + Jaune'; DE: 'Schwarz + Magenta + Gelb'; IT: 'Nero + Magenta + Giallo';
     ES: 'Negro + Magenta + Amarillo'; PT: 'Preto + Magenta + Amarelo'; AF: 'Swart + Magenta + Geel'),
    (EN: 'Black + Cyan + Magenta + Yellow'; PL: 'Czarny + Cyjan + Magenta + Żółty'; CS: 'Černá + Azurová + Purpurová + Žlutá';
     FR: 'Noir + Cyan + Magenta + Jaune'; DE: 'Schwarz + Cyan + Magenta + Gelb'; IT: 'Nero + Ciano + Magenta + Giallo';
     ES: 'Negro + Cian + Magenta + Amarillo'; PT: 'Preto + Ciano + Magenta + Amarelo'; AF: 'Swart + Siaan + Magenta + Geel'),
    (EN: 'Move image'; PL: 'Przesuwanie obrazu'; CS: 'Posunout obrázek';
     FR: 'Déplacer l’image'; DE: 'Bild verschieben'; IT: 'Sposta immagine';
     ES: 'Mover imagen'; PT: 'Mover imagem'; AF: 'Skuif beeld'),
    (EN: 'Space + LMB'; PL: 'Spacja + LPM'; CS: 'Mezerník + LMB';
     FR: 'Espace + LMB'; DE: 'Leertaste + LMB'; IT: 'Spazio + LMB';
     ES: 'Espacio + LMB'; PT: 'Espaço + LMB'; AF: 'Spatiebalk + LMB'),
    (EN: 'or MMB'; PL: 'lub ŚPM'; CS: 'nebo MMB';
     FR: 'ou MMB'; DE: 'oder MMB'; IT: 'o MMB';
     ES: 'o MMB'; PT: 'ou MMB'; AF: 'of MMB'),
    (EN: 'The image has not been saved.'; PL: 'Obraz nie został zapisany.'; CS: 'Obrázek nebyl uložen.';
     FR: 'L’image n’a pas été enregistrée.'; DE: 'Das Bild wurde nicht gespeichert.'; IT: 'L''immagine non è stata salvata.';
     ES: 'La imagen no se ha guardado.'; PT: 'A imagem não foi guardada.'; AF: 'Die beeld is nie gestoor nie.'),
    (EN: 'Do you want to save your changes before closing?'; PL: 'Czy chcesz zapisać zmiany przed zamknięciem?'; CS: 'Chcete uložit změny před zavřením?';
     FR: 'Voulez-vous enregistrer les modifications avant de fermer ?'; DE: 'Möchten Sie die Änderungen vor dem Schließen speichern?'; IT: 'Vuoi salvare le modifiche prima di chiudere?';
     ES: '¿Quieres guardar los cambios antes de cerrar?'; PT: 'Quer guardar as alterações antes de fechar?'; AF: 'Wil u die veranderinge stoor voordat u sluit?'),
    (EN: 'No codec to read the file.'; PL: 'Brak kodeka do odczytu pliku.'; CS: 'Žádný kodek pro čtení souboru.';
     FR: 'Aucun codec pour lire le fichier.'; DE: 'Kein Codec zum Lesen der Datei.'; IT: 'Nessun codec per leggere il file.';
     ES: 'No hay códec para leer el archivo.'; PT: 'Não há codec para ler o ficheiro.'; AF: 'Geen kodek om die lêer te lees nie.'),
    (EN: 'A codec from Microsoft Store is needed to open this file: %s.'; PL: 'Do otwarcia tego pliku potrzebny jest kodek z Microsoft Store: %s.'; CS: 'K otevření tohoto souboru je potřeba kodek z Microsoft Store: %s.';
     FR: 'Un codec du Microsoft Store est nécessaire pour ouvrir ce fichier : %s.'; DE: 'Zum Öffnen dieser Datei wird ein Codec aus dem Microsoft Store benötigt: %s.'; IT: 'Per aprire questo file è necessario un codec da Microsoft Store: %s.';
     ES: 'Para abrir este archivo se necesita un códec de Microsoft Store: %s.'; PT: 'Para abrir este ficheiro é necessário um codec da Microsoft Store: %s.'; AF: '’n Kodek uit die Microsoft Store is nodig om hierdie lêer oop te maak: %s.'),
    (EN: 'No TIFF encoder in the system.'; PL: 'Brak enkodera TIFF w systemie'; CS: 'V systému není enkodér TIFF.';
     FR: 'Aucun encodeur TIFF dans le système.'; DE: 'Kein TIFF-Encoder im System.'; IT: 'Nessun codificatore TIFF nel sistema.';
     ES: 'No hay codificador TIFF en el sistema.'; PT: 'Não há codificador TIFF no sistema.'; AF: 'Geen TIFF-enkodeerder in die stelsel nie.'),
    (EN: 'TIFF save error'; PL: 'Błąd zapisu TIFF'; CS: 'Chyba uložení TIFF';
     FR: 'Erreur d’enregistrement TIFF'; DE: 'Fehler beim Speichern von TIFF'; IT: 'Errore di salvataggio TIFF';
     ES: 'Error al guardar TIFF'; PT: 'Erro ao guardar TIFF'; AF: 'Fout by die stoor van TIFF'),
    (EN: 'Unsupported save format: %s'; PL: 'Nieobsługiwany format zapisu: %s'; CS: 'Nepodporovaný formát uložení: %s';
     FR: 'Format d’enregistrement non pris en charge : %s'; DE: 'Nicht unterstütztes Speicherformat: %s'; IT: 'Formato di salvataggio non supportato: %s';
     ES: 'Formato de guardado no compatible: %s'; PT: 'Formato de gravação não suportado: %s'; AF: 'Ongesteunde stoorformaat: %s'),
    (EN: 'Raster CMYK...'; PL: 'Raster CMYK...'; CS: 'Rastr CMYK...';
     FR: 'Trame CMJN…'; DE: 'CMYK-Raster...'; IT: 'Retino CMYK...';
     ES: 'Trama CMYK...'; PT: 'Retícula CMYK...'; AF: 'CMYK-raster...'),
    (EN: 'Timelapse...'; PL: 'Timelapse...'; CS: 'Timelapse...';
     FR: 'Timelapse…'; DE: 'Timelapse...'; IT: 'Timelapse...';
     ES: 'Timelapse...'; PT: 'Timelapse...'; AF: 'Timelapse...'),
    (EN: 'Stereogram...'; PL: 'Stereogram...'; CS: 'Stereogram...';
     FR: 'Stéréogramme…'; DE: 'Stereogramm...'; IT: 'Stereogramma...';
     ES: 'Estereograma...'; PT: 'Estereograma...'; AF: 'Stereogram...'),
    (EN: 'Background removal...'; PL: 'Usuwanie tła...'; CS: 'Odstranění pozadí...';
     FR: 'Suppression de l’arrière-plan…'; DE: 'Hintergrund entfernen...'; IT: 'Rimozione sfondo...';
     ES: 'Eliminación del fondo...'; PT: 'Remoção do fundo...'; AF: 'Verwyder agtergrond...'),
    (EN: 'Dot scale (%):'; PL: 'Skala kropki (%):'; CS: 'Škála bodu (%):';
     FR: 'Échelle du point (%) :'; DE: 'Punktskala (%):'; IT: 'Scala del punto (%):';
     ES: 'Escala del punto (%):'; PT: 'Escala do ponto (%):'; AF: 'Puntskaal (%):'),
    (EN: 'Stereogram'; PL: 'Stereogram'; CS: 'Stereogram';
     FR: 'Stéréogramme'; DE: 'Stereogramm'; IT: 'Stereogramma';
     ES: 'Estereograma'; PT: 'Estereograma'; AF: 'Stereogram'),
    (EN: 'Output mode:'; PL: 'Tryb wyjścia:'; CS: 'Režim výstupu:';
     FR: 'Mode de sortie :'; DE: 'Ausgabemodus:'; IT: 'Modalità di uscita:';
     ES: 'Modo de salida:'; PT: 'Modo de saída:'; AF: 'Uitsetmodus:'),
    (EN: 'Autostereogram (SIRDS)'; PL: 'Autostereogram (SIRDS)'; CS: 'Autostereogram (SIRDS)';
     FR: 'Autostéréogramme (SIRDS)'; DE: 'Autostereogramm (SIRDS)'; IT: 'Autostereogramma (SIRDS)';
     ES: 'Autoestereograma (SIRDS)'; PT: 'Autoestereograma (SIRDS)'; AF: 'Outostereogram (SIRDS)'),
    (EN: 'Anaglyph (red-cyan glasses)'; PL: 'Anaglif (okulary czerwono-cyjanowe)'; CS: 'Anaglyf (brýle červeno-tyrkysové)';
     FR: 'Anaglyphe (lunettes rouge-cyan)'; DE: 'Anaglyphe (Rot-Cyan-Brille)'; IT: 'Anaglifo (occhiali rosso-ciano)';
     ES: 'Anaglifo (gafas rojo-cian)'; PT: 'Anáglifo (óculos vermelho-ciano)'; AF: 'Anaglief (rooi-siaan bril)'),
    (EN: 'Period (px):'; PL: 'Odstęp (px):'; CS: 'Mezera (px):';
     FR: 'Intervalle (px) :'; DE: 'Abstand (px):'; IT: 'Periodo (px):';
     ES: 'Periodo (px):'; PT: 'Período (px):'; AF: 'Periode (px):'),
    (EN: 'Depth (px):'; PL: 'Głębia (px):'; CS: 'Hloubka (px):';
     FR: 'Profondeur (px) :'; DE: 'Tiefe (px):'; IT: 'Profondità (px):';
     ES: 'Profundidad (px):'; PT: 'Profundidade (px):'; AF: 'Diepte (px):'),
    (EN: 'Random seed'; PL: 'Losowy zasiew'; CS: 'Náhodný klíč';
     FR: 'Graine aléatoire'; DE: 'Zufallssamen'; IT: 'Seme casuale';
     ES: 'Semilla aleatoria'; PT: 'Semente aleatória'; AF: 'Lukrake saad'),
    (EN: '3840 × 2160'; PL: '3840 × 2160'; CS: '3840 × 2160';
     FR: '3840 × 2160'; DE: '3840 × 2160'; IT: '3840 × 2160';
     ES: '3840 × 2160'; PT: '3840 × 2160'; AF: '3840 × 2160'),
    (EN: '1920 × 1080'; PL: '1920 × 1080'; CS: '1920 × 1080';
     FR: '1920 × 1080'; DE: '1920 × 1080'; IT: '1920 × 1080';
     ES: '1920 × 1080'; PT: '1920 × 1080'; AF: '1920 × 1080'),
    (EN: '1280 × 720'; PL: '1280 × 720'; CS: '1280 × 720';
     FR: '1280 × 720'; DE: '1280 × 720'; IT: '1280 × 720';
     ES: '1280 × 720'; PT: '1280 × 720'; AF: '1280 × 720'),
    (EN: 'Alphabetically'; PL: 'Alfabetycznie'; CS: 'Abecedně';
     FR: 'Alphabétiquement'; DE: 'Alphabetisch'; IT: 'Alfabeticamente';
     ES: 'Alfabéticamente'; PT: 'Alfabeticamente'; AF: 'Alfabeties'),
    (EN: 'By creation date'; PL: 'Według daty utworzenia'; CS: 'Podle data vytvoření';
     FR: 'Par date de création'; DE: 'Nach Erstellungsdatum'; IT: 'Per data di creazione';
     ES: 'Por fecha de creación'; PT: 'Por data de criação'; AF: 'Volgens skeppingsdatum'),
    (EN: 'Save to file'; PL: 'Zapisz do pliku'; CS: 'Uložit do souboru';
     FR: 'Enregistrer dans un fichier'; DE: 'In Datei speichern'; IT: 'Salva su file';
     ES: 'Guardar en archivo'; PT: 'Guardar num ficheiro'; AF: 'Stoor na lêer'),
    (EN: 'Show as presentation'; PL: 'Pokaż jako prezentację'; CS: 'Zobrazit jako prezentaci';
     FR: 'Afficher comme présentation'; DE: 'Als Präsentation anzeigen'; IT: 'Mostra come presentazione';
     ES: 'Mostrar como presentación'; PT: 'Mostrar como apresentação'; AF: 'Wys as aanbieding'),
    (EN: 'In window'; PL: 'W oknie'; CS: 'V okně';
     FR: 'Dans une fenêtre'; DE: 'Im Fenster'; IT: 'Nella finestra';
     ES: 'En ventana'; PT: 'Em janela'; AF: 'In ''n venster'),
    (EN: 'Full screen'; PL: 'Pełny ekran'; CS: 'Na celou obrazovku';
     FR: 'Plein écran'; DE: 'Vollbild'; IT: 'Schermo intero';
     ES: 'Pantalla completa'; PT: 'Ecrã inteiro'; AF: 'Volskerm'),
    (EN: 'Timelapse'; PL: 'Timelapse'; CS: 'Timelapse';
     FR: 'Timelapse'; DE: 'Timelapse'; IT: 'Timelapse';
     ES: 'Timelapse'; PT: 'Timelapse'; AF: 'Timelapse'),
    (EN: 'Frames per second:'; PL: 'Klatki na sekundę:'; CS: 'Snímků za sekundu:';
     FR: 'Images par seconde :'; DE: 'Bilder pro Sekunde:'; IT: 'Fotogrammi al secondo:';
     ES: 'Fotogramas por segundo:'; PT: 'Fotogramas por segundo:'; AF: 'Raampies per sekonde:'),
    (EN: 'Hold first frame (s):'; PL: 'Przytrzymaj pierwszą klatkę (s):'; CS: 'Podržet první snímek (s):';
     FR: 'Garder la première image (s) :'; DE: 'Erstes Bild halten (s):'; IT: 'Mantieni primo fotogramma (s):';
     ES: 'Mantener primer fotograma (s):'; PT: 'Manter primeiro fotograma (s):'; AF: 'Hou eerste raampie (s):'),
    (EN: 'Hold last frame (s):'; PL: 'Przytrzymaj ostatnią klatkę (s):'; CS: 'Podržet poslední snímek (s):';
     FR: 'Garder la dernière image (s) :'; DE: 'Letztes Bild halten (s):'; IT: 'Mantieni ultimo fotogramma (s):';
     ES: 'Mantener último fotograma (s):'; PT: 'Manter último fotograma (s):'; AF: 'Hou laaste raampie (s):'),
    (EN: 'Invalid frame rate'; PL: 'Nieprawidłowa liczba klatek'; CS: 'Neplatný počet snímků za sekundu';
     FR: 'Cadence d’images invalide'; DE: 'Ungültige Bildrate'; IT: 'Frame rate non valido';
     ES: 'Velocidad de fotogramas inválida'; PT: 'Número de fotogramas por segundo inválido'; AF: 'Ongeldige raamtempo'),
    (EN: 'Cannot initialise video encoding'; PL: 'Nie można zainicjalizować kodowania wideo'; CS: 'Nelze inicializovat kódování videa';
     FR: 'Impossible d’initialiser l’encodage vidéo'; DE: 'Video-Encoding kann nicht initialisiert werden'; IT: 'Impossibile inizializzare la codifica video';
     ES: 'No se puede inicializar la codificación de vídeo'; PT: 'Não é possível inicializar a codificação de vídeo'; AF: 'Kan nie video-enkodering initialiseer nie'),
    (EN: 'Cannot create output file'; PL: 'Nie można utworzyć pliku wynikowego'; CS: 'Nelze vytvořit výstupní soubor';
     FR: 'Impossible de créer le fichier de sortie'; DE: 'Ausgabedatei kann nicht erstellt werden'; IT: 'Impossibile creare il file di output';
     ES: 'No se puede crear el archivo de salida'; PT: 'Não é possível criar o ficheiro de saída'; AF: 'Kan nie uitsetlêer skep nie'),
    (EN: 'Cannot create video stream'; PL: 'Nie można utworzyć strumienia wideo'; CS: 'Nelze vytvořit video stream';
     FR: 'Impossible de créer le flux vidéo'; DE: 'Videostream kann nicht erstellt werden'; IT: 'Impossibile creare lo stream video';
     ES: 'No se puede crear el flujo de vídeo'; PT: 'Não é possível criar o fluxo de vídeo'; AF: 'Kan nie videostroom skep nie'),
    (EN: 'Cannot initialise video encoder'; PL: 'Nie można zainicjalizować enkodera wideo'; CS: 'Nelze inicializovat video enkodér';
     FR: 'Impossible d’initialiser l’encodeur vidéo'; DE: 'Video-Encoder kann nicht initialisiert werden'; IT: 'Impossibile inizializzare il codificatore video';
     ES: 'No se puede inicializar el codificador de vídeo'; PT: 'Não é possível inicializar o codificador de vídeo'; AF: 'Kan nie video-enkodeerder initialiseer nie'),
    (EN: 'Cannot start writing video'; PL: 'Nie można rozpocząć zapisu wideo'; CS: 'Nelze začít zapisovat video';
     FR: 'Impossible de démarrer l’écriture de la vidéo'; DE: 'Videoaufnahme kann nicht gestartet werden'; IT: 'Impossibile avviare la scrittura del video';
     ES: 'No se puede iniciar la escritura del vídeo'; PT: 'Não é possível iniciar a gravação do vídeo'; AF: 'Kan nie begin om video te skryf nie'),
    (EN: 'Cannot write video frame'; PL: 'Nie można zapisać klatki wideo'; CS: 'Nelze zapsat snímek videa';
     FR: 'Impossible d’écrire la frame vidéo'; DE: 'Videoframe kann nicht geschrieben werden'; IT: 'Impossibile scrivere il frame video';
     ES: 'No se puede escribir el fotograma de vídeo'; PT: 'Não é possível gravar o fotograma de vídeo'; AF: 'Kan nie videoraam skryf nie'),
    (EN: 'Cannot save video file'; PL: 'Nie można zapisać pliku wideo'; CS: 'Nelze uložit video soubor';
     FR: 'Impossible d’enregistrer le fichier vidéo'; DE: 'Videodatei kann nicht gespeichert werden'; IT: 'Impossibile salvare il file video';
     ES: 'No se puede guardar el archivo de vídeo'; PT: 'Não é possível guardar o ficheiro de vídeo'; AF: 'Kan nie videolêer stoor nie'),
    (EN: 'No video encoder available (H.264 or WMV)'; PL: 'Brak dostępnego enkodera wideo (H.264 lub WMV)'; CS: 'Není k dispozici video enkodér (H.264 nebo WMV)';
     FR: 'Aucun encodeur vidéo disponible (H.264 ou WMV)'; DE: 'Kein Video-Encoder verfügbar (H.264 oder WMV)'; IT: 'Nessun codificatore video disponibile (H.264 o WMV)';
     ES: 'No hay codificador de vídeo disponible (H.264 o WMV)'; PT: 'Nenhum codificador de vídeo disponível (H.264 ou WMV)'; AF: 'Geen video-enkodeerder beskikbaar (H.264 of WMV)'),
    (EN: 'File name:'; PL: 'Nazwa pliku:'; CS: 'Název souboru:';
     FR: 'Nom du fichier :'; DE: 'Dateiname:'; IT: 'Nome file:';
     ES: 'Nombre del archivo:'; PT: 'Nome do ficheiro:'; AF: 'Lêernaam:'),
    (EN: 'Paint brush...'; PL: 'Pędzel malowania...'; CS: 'Štětec malování...';
     FR: 'Pinceau de peinture…'; DE: 'Malpinsel...'; IT: 'Pennello pittura...';
     ES: 'Pincel de pintura...'; PT: 'Pincel de pintura...'; AF: 'Verfkwas...'),
    (EN: 'Retouch'; PL: 'Retusz'; CS: 'Retuš';
     FR: 'Retouche'; DE: 'Retusche'; IT: 'Ritocco';
     ES: 'Retoque'; PT: 'Retoque'; AF: 'Retouchering'),
    (EN: 'Erase'; PL: 'Wymaż'; CS: 'Vymazat';
     FR: 'Effacer'; DE: 'Radieren'; IT: 'Cancella';
     ES: 'Borrar'; PT: 'Apagar'; AF: 'Vee uit'),
    (EN: 'Restore'; PL: 'Przywróć'; CS: 'Obnovit';
     FR: 'Restaurer'; DE: 'Wiederherstellen'; IT: 'Ripristina';
     ES: 'Restaurar'; PT: 'Restaurar'; AF: 'Herstel'),
    (EN: 'Brush size:'; PL: 'Wielkość pędzla:'; CS: 'Velikost štětce:';
     FR: 'Taille du pinceau :'; DE: 'Pinselgröße:'; IT: 'Dimensione pennello:';
     ES: 'Tamaño del pincel:'; PT: 'Tamanho do pincel:'; AF: 'Kwasgrootte:'),
    (EN: 'Background removal'; PL: 'Usuwanie tła'; CS: 'Odstranění pozadí';
     FR: 'Suppression de l’arrière-plan'; DE: 'Hintergrund entfernen'; IT: 'Rimozione sfondo';
     ES: 'Eliminación del fondo'; PT: 'Remoção do fundo'; AF: 'Verwyder agtergrond'),
    (EN: 'Corner from which to remove background:'; PL: 'Róg, od którego usunąć tło:'; CS: 'Roh, od kterého odebrat pozadí:';
     FR: 'Coin à partir duquel supprimer l’arrière-plan :'; DE: 'Ecke, von der aus der Hintergrund entfernt wird:'; IT: 'Angolo da cui rimuovere lo sfondo:';
     ES: 'Esquina desde la que eliminar el fondo:'; PT: 'Canto a partir do qual remover o fundo:'; AF: 'Hoek van waaruit agtergrond verwyder word:'),
    (EN: 'Tolerance'; PL: 'Tolerancja'; CS: 'Tolerance';
     FR: 'Tolérance'; DE: 'Toleranz'; IT: 'Tolleranza';
     ES: 'Tolerancia'; PT: 'Tolerância'; AF: 'Toleransie'),
    (EN: 'Eraser'; PL: 'Gumka'; CS: 'Guma';
     FR: 'Gomme'; DE: 'Radiergummi'; IT: 'Gomma';
     ES: 'Goma'; PT: 'Borracha'; AF: 'Uitveër'),
    (EN: 'Black (PRL)'; PL: 'Czarny (PRL)'; CS: 'Černá (PRL)';
     FR: 'Noir (PRL)'; DE: 'Schwarz (PRL)'; IT: 'Nero (PRL)';
     ES: 'Negro (PRL)'; PT: 'Preto (PRL)'; AF: 'Swart (PRL)'),
    (EN: 'Violet (West)'; PL: 'Fioletowy (Zachód)'; CS: 'Fialová (Západ)';
     FR: 'Violet (Ouest)'; DE: 'Violett (West)'; IT: 'Viola (Ovest)';
     ES: 'Violeta (Occidente)'; PT: 'Violeta (Ocidente)'; AF: 'Violet (Weste)'),
    (EN: 'Navy (offset)'; PL: 'Granatowy (offset)'; CS: 'Tmavě modrá (offset)';
     FR: 'Bleu marine (offset)'; DE: 'Marineblau (Offset)'; IT: 'Blu navy (offset)';
     ES: 'Azul marino (offset)'; PT: 'Azul-marinho (offset)'; AF: 'Marineblou (offset)'),
    (EN: 'Red (stamps)'; PL: 'Czerwony (stemple)'; CS: 'Červená (razítka)';
     FR: 'Rouge (tampons)'; DE: 'Rot (Stempel)'; IT: 'Rosso (timbri)';
     ES: 'Rojo (sellos)'; PT: 'Vermelho (carimbos)'; AF: 'Rooi (stempels)'),
    (EN: 'PRL samizdat - white-protein duplicator, sooty ink, smeared stencil'; PL: 'Drugi obieg PRL — powielacz białkowy, okopcony tusz, rozmazana matryca'; CS: 'Samizdat v PRL — bílkovinný cyklostyl, sazovitý inkoust, rozmazaná matrice';
     FR: 'Samizdat de la PRL — duplicateur à albumine, encre fuligineuse, stencil baveux'; DE: 'PRL-Samisdat – Eiweiß-Vervielfältiger, rußige Tinte, verschmierte Schablone'; IT: 'Samizdat della PRL — duplicatore a proteine, inchiostro fuligginoso, matrice sbavata';
     ES: 'Samizdat de la PRL — multicopista de proteína, tinta hollinienta, matriz embadurnada'; PT: 'Samizdat da PRL — duplicador de proteína, tinta fuliginosa, stencil borrado'; AF: 'PRL-samizdat — proteïen-verveelvuldiger, roetige ink, uitgesmeerde stensil'),
    (EN: 'Western spirit duplicator - crystal violet dye, alcohol smell'; PL: 'Zachodni powielacz spirytusowy — fiolet krystaliczny, zapach alkoholu'; CS: 'Západní lihový cyklostyl — krystalická violeť, zápach alkoholu';
     FR: 'Duplicateur à alcool occidental — violet de méthyle, odeur d’alcool'; DE: 'Westlicher Spiritus-Umdrucker – Kristallviolett, Alkoholgeruch'; IT: 'Duplicatore ad alcol occidentale — violetto di metile, odore di alcol';
     ES: 'Multicopista de alcohol occidental — violeta cristal, olor a alcohol'; PT: 'Duplicador a álcool ocidental — violeta cristal, cheiro a álcool'; AF: 'Westerse alkohol-verveelvuldiger — kristalviolet, alkoholreuk'),
    (EN: 'Offset duplicator master - office copy'; PL: 'Matryca powielacza offsetowego — kopia biurowa'; CS: 'Matrice offsetového cyklostylu — kancelářská kopie';
     FR: 'Matrice de duplicateur offset — copie de bureau'; DE: 'Offset-Umdruckvorlage – Bürokopie'; IT: 'Matrice per duplicatore offset — copia d''ufficio';
     ES: 'Matriz de multicopista offset — copia de oficina'; PT: 'Matriz de duplicador offset — cópia de escritório'; AF: 'Offset-verveelvuldiger-matrijs — kantoorafskrif'),
    (EN: 'Stamps, headings and official forms'; PL: 'Stemple, nagłówki i formularze urzędowe'; CS: 'Razítka, nadpisy a úřední formuláře';
     FR: 'Tampons, en-têtes et formulaires officiels'; DE: 'Stempel, Überschriften und Formulare'; IT: 'Timbri, intestazioni e moduli ufficiali';
     ES: 'Sellos, encabezados y formularios oficiales'; PT: 'Carimbos, cabeçalhos e formulários oficiais'; AF: 'Stempels, opskrifte en amptelike vorms'),
    (EN: 'Western offices - less common ink'; PL: 'Zachodnie biura — rzadszy tusz'; CS: 'Západní kanceláře — méně obvyklý inkoust';
     FR: 'Bureaux occidentaux — encre moins courante'; DE: 'Westliche Büros – seltenere Tinte'; IT: 'Uffici occidentali — inchiostro meno comune';
     ES: 'Oficinas occidentales — tinta menos común'; PT: 'Escritórios ocidentais — tinta menos comum'; AF: 'Westerse kantore — minder algemene ink'),
    (EN: 'Faded, aged copy'; PL: 'Wyblakła, stara kopia'; CS: 'Vybledlá, zestárlá kopie';
     FR: 'Copie pâlie et vieillie'; DE: 'Verblasste, gealterte Kopie'; IT: 'Copia sbiadita e invecchiata';
     ES: 'Copia desvaída y envejecida'; PT: 'Cópia desbotada e envelhecida'; AF: 'Vervaagde, verouderde afskrif'),
    (EN: 'Ink wear:'; PL: 'Zużycie tuszu:'; CS: 'Opotřebení inkoustu:';
     FR: 'Usure de l’encre :'; DE: 'Tintenabnutzung:'; IT: 'Usura dell''inchiostro:';
     ES: 'Desgaste de la tinta:'; PT: 'Desgaste da tinta:'; AF: 'Inkslytasie:'),
    (EN: 'Paint brush'; PL: 'Pędzel malowania'; CS: 'Štětec malování';
     FR: 'Pinceau de peinture'; DE: 'Malpinsel'; IT: 'Pennello pittura';
     ES: 'Pincel de pintura'; PT: 'Pincel de pintura'; AF: 'Verfkwas'),
    (EN: 'Clone brush'; PL: 'Pędzel klonowania'; CS: 'Štětec klonování';
     FR: 'Pinceau de clonage'; DE: 'Klonierpinsel'; IT: 'Pennello clonazione';
     ES: 'Pincel de clonación'; PT: 'Pincel de clonagem'; AF: 'Kloonkwas'),
    (EN: 'Dodge'; PL: 'Rozjaśnianie'; CS: 'Zesvětlení';
     FR: 'Éclaircir'; DE: 'Abwedeln'; IT: 'Schiarisci';
     ES: 'Sobreexponer'; PT: 'Clarear'; AF: 'Verhelder'),
    (EN: 'Burn'; PL: 'Ściemnianie'; CS: 'Ztmavení';
     FR: 'Assombrir'; DE: 'Nachbelichten'; IT: 'Oscura';
     ES: 'Subexponer'; PT: 'Escurecer'; AF: 'Verdonker'),
    (EN: 'Brightness brush'; PL: 'Pędzel jasności'; CS: 'Štětec jasu';
     FR: 'Pinceau de luminosité'; DE: 'Helligkeitspinsel'; IT: 'Pennello luminosità';
     ES: 'Pincel de brillo'; PT: 'Pincel de brilho'; AF: 'Helderheidskwas'),
    (EN: 'Focus brush'; PL: 'Pędzel ostrości'; CS: 'Štětec ostrosti';
     FR: 'Pinceau de netteté'; DE: 'Schärfepinsel'; IT: 'Pennello nitidezza';
     ES: 'Pincel de nitidez'; PT: 'Pincel de nitidez'; AF: 'Skerptekwas'),
    (EN: 'Bucket'; PL: 'Zalewanie'; CS: 'Kbelík';
     FR: 'Seau'; DE: 'Farbeimer'; IT: 'Secchiello';
     ES: 'Bote de pintura'; PT: 'Balde'; AF: 'Emmer'),
    (EN: 'Eyedropper'; PL: 'Próbnik'; CS: 'Kapátko';
     FR: 'Pipette'; DE: 'Pipette'; IT: 'Contagocce';
     ES: 'Cuentagotas'; PT: 'Conta-gotas'; AF: 'Pipet'),
    (EN: 'Elliptical selection'; PL: 'Zaznaczenie eliptyczne'; CS: 'Eliptický výběr';
     FR: 'Sélection elliptique'; DE: 'Elliptische Auswahl'; IT: 'Selezione ellittica';
     ES: 'Selección elíptica'; PT: 'Seleção elíptica'; AF: 'Elliptiese seleksie'),
    (EN: 'Rectangular selection'; PL: 'Zaznaczenie prostokątne'; CS: 'Obdélníkový výběr';
     FR: 'Sélection rectangulaire'; DE: 'Rechteckige Auswahl'; IT: 'Selezione rettangolare';
     ES: 'Selección rectangular'; PT: 'Seleção retangular'; AF: 'Reghoekige seleksie'),
    (EN: 'Selection display'; PL: 'Podgląd zaznaczenia'; CS: 'Zobrazení výběru';
     FR: 'Affichage de la sélection'; DE: 'Auswahl-Anzeige'; IT: 'Visualizzazione selezione';
     ES: 'Visualización de selección'; PT: 'Exibição de seleção'; AF: 'Uitstalling van seleksie'),
    (EN: 'Selection outline'; PL: 'Obrys'; CS: 'Obrys výběru';
     FR: 'Contour de sélection'; DE: 'Auswahlumriss'; IT: 'Contorno selezione';
     ES: 'Contorno de selección'; PT: 'Contorno de seleção'; AF: 'Seleksie-omtrek'),
    (EN: 'Filled'; PL: 'Wypełnione'; CS: 'Vyplněno';
     FR: 'Rempli'; DE: 'Gefüllt'; IT: 'Riempito';
     ES: 'Relleno'; PT: 'Preenchido'; AF: 'Gevul'),
    (EN: 'Protection mask'; PL: 'Maska ochronna'; CS: 'Ochranná maska';
     FR: 'Masque de protection'; DE: 'Schutzmaske'; IT: 'Maschera di protezione';
     ES: 'Máscara de protección'; PT: 'Máscara de proteção'; AF: 'Beskermingsmasker'),
    (EN: 'Cover'; PL: 'Zakryj'; CS: 'Zakrýt';
     FR: 'Couvrir'; DE: 'Abdecken'; IT: 'Copri';
     ES: 'Cubrir'; PT: 'Cobrir'; AF: 'Bedek'),
    (EN: 'Uncover'; PL: 'Odkryj'; CS: 'Odkrýt';
     FR: 'Découvrir'; DE: 'Aufdecken'; IT: 'Scopri';
     ES: 'Descubrir'; PT: 'Descobrir'; AF: 'Ontbloot'),
    (EN: 'Show protection mask'; PL: 'Pokaż maskę ochronną'; CS: 'Zobrazit ochrannou masku';
     FR: 'Afficher le masque de protection'; DE: 'Schutzmaske anzeigen'; IT: 'Mostra maschera di protezione';
     ES: 'Mostrar máscara de protección'; PT: 'Mostrar máscara de proteção'; AF: 'Wys beskermingsmasker'),
    (EN: 'Clear protection mask'; PL: 'Wyczyść maskę ochronną'; CS: 'Vymazat ochrannou masku';
     FR: 'Effacer le masque de protection'; DE: 'Schutzmaske löschen'; IT: 'Cancella maschera di protezione';
     ES: 'Borrar máscara de protección'; PT: 'Limpar máscara de proteção'; AF: 'Vee beskermingsmasker uit'),
    (EN: 'Protect selection'; PL: 'Chroń zaznaczenie'; CS: 'Chránit výběr';
     FR: 'Protéger la sélection'; DE: 'Auswahl schützen'; IT: 'Proteggi selezione';
     ES: 'Proteger selección'; PT: 'Proteger seleção'; AF: 'Beskerm seleksie'),
    (EN: 'Unprotect'; PL: 'Odwołaj ochronę'; CS: 'Zrušit ochranu';
     FR: 'Déprotéger'; DE: 'Schutz aufheben'; IT: 'Rimuovi protezione';
     ES: 'Desproteger'; PT: 'Remover proteção'; AF: 'Verwyder beskerming'),
    (EN: 'Lasso'; PL: 'Lasso'; CS: 'Laso';
     FR: 'Lasso'; DE: 'Lasso'; IT: 'Lazo';
     ES: 'Lazo'; PT: 'Laço'; AF: 'Lasso'),
    (EN: 'Magic wand'; PL: 'Różdżka'; CS: 'Kouzelná hůlka';
     FR: 'Baguette magique'; DE: 'Zauberstab'; IT: 'Bacchetta magica';
     ES: 'Varita mágica'; PT: 'Varinha mágica'; AF: 'Towerstaf'),
    (EN: 'Selection...'; PL: 'Zaznaczenie...'; CS: 'Výběr...';
     FR: 'Sélection…'; DE: 'Auswahl...'; IT: 'Selezione...';
     ES: 'Selección...'; PT: 'Seleção...'; AF: 'Seleksie...'),
    (EN: 'Selection'; PL: 'Zaznaczenie'; CS: 'Výběr';
     FR: 'Sélection'; DE: 'Auswahl'; IT: 'Selezione';
     ES: 'Selección'; PT: 'Seleção'; AF: 'Seleksie'),
    (EN: 'Mask'; PL: 'Maska'; CS: 'Maska';
     FR: 'Masque'; DE: 'Maske'; IT: 'Maschera';
     ES: 'Máscara'; PT: 'Máscara'; AF: 'Masker'),
    (EN: 'Batch processing'; PL: 'Przetwarzanie wsadowe'; CS: 'Dávkové zpracování';
     FR: 'Traitement par lots'; DE: 'Stapelverarbeitung'; IT: 'Elaborazione batch';
     ES: 'Procesamiento por lotes'; PT: 'Processamento em lote'; AF: 'Bondelverwerking'),
    (EN: 'Distort'; PL: 'Zniekształcenia'; CS: 'Zkreslení';
     FR: 'Distorsions'; DE: 'Verzerrungen'; IT: 'Distorsioni';
     ES: 'Distorsiones'; PT: 'Distorções'; AF: 'Verdistortings'),
    (EN: 'Load preset'; PL: 'Wczytaj ustawienie'; CS: 'Načíst předvolbu';
     FR: 'Charger le préréglage'; DE: 'Voreinstellung laden'; IT: 'Carica predefinito';
     ES: 'Cargar preajuste'; PT: 'Carregar predefinição'; AF: 'Laai voorinstelling'),
    (EN: 'Save preset'; PL: 'Zapisz ustawienie'; CS: 'Uložit předvolbu';
     FR: 'Enregistrer le préréglage'; DE: 'Voreinstellung speichern'; IT: 'Salva predefinito';
     ES: 'Guardar preajuste'; PT: 'Guardar predefinição'; AF: 'Stoor voorinstelling'),
    (EN: 'Fill colour'; PL: 'Kolor wypełnienia'; CS: 'Barva výplně';
     FR: 'Couleur de remplissage'; DE: 'Füllfarbe'; IT: 'Colore di riempimento';
     ES: 'Color de relleno'; PT: 'Cor de preenchimento'; AF: 'Vulkleur'),
    (EN: 'Click the preview to set the white point'; PL: 'Kliknij podgląd, aby ustawić punkt bieli'; CS: 'Klepněte na náhled pro nastavení bodu bílé';
     FR: 'Cliquez sur l’aperçu pour définir le point blanc'; DE: 'Klicken Sie auf die Vorschau, um den Weißpunkt festzulegen'; IT: 'Fare clic sull''anteprima per impostare il punto di bianco';
     ES: 'Haga clic en la vista previa para establecer el punto blanco'; PT: 'Clique na pré-visualização para definir o ponto branco'; AF: 'Klik die voorskou om die witpunt te stel'),
    (EN: 'Colour replacement brush'; PL: 'Pędzel zamiany koloru'; CS: 'Štětec náhrady barvy';
     FR: 'Pinceau de remplacement de couleur'; DE: 'Farbersetzungspinsel'; IT: 'Pennello sostituzione colore';
     ES: 'Pincel de reemplazo de color'; PT: 'Pincel de substituição de cor'; AF: 'Kleurvervangkwas'),
    (EN: 'Colour to replace'; PL: 'Kolor do zamiany'; CS: 'Barva k nahrazení';
     FR: 'Couleur à remplacer'; DE: 'Zu ersetzende Farbe'; IT: 'Colore da sostituire';
     ES: 'Color a reemplazar'; PT: 'Cor a substituir'; AF: 'Kleur om te vervang'),
    (EN: 'Replacement colour'; PL: 'Kolor nowy'; CS: 'Náhradní barva';
     FR: 'Couleur de remplacement'; DE: 'Ersatzfarbe'; IT: 'Colore di sostituzione';
     ES: 'Color de reemplazo'; PT: 'Cor de substituição'; AF: 'Vervangende kleur'),
    (EN: 'Retain shading'; PL: 'Zachowaj cienie'; CS: 'Zachovat stíny';
     FR: 'Conserver les ombrages'; DE: 'Schattierungen beibehalten'; IT: 'Mantieni le ombreggiature';
     ES: 'Conservar sombras'; PT: 'Manter sombras'; AF: 'Hou skaduwee'),
    (EN: 'Protect the selected area from effects'; PL: 'Chroń zaznaczenie przed efektami'; CS: 'Chránit výběr před efekty';
     FR: 'Protéger la sélection contre les effets'; DE: 'Auswahl vor Effekten schützen'; IT: 'Proteggi la selezione dagli effetti';
     ES: 'Proteger la selección de los efectos'; PT: 'Proteger a seleção dos efeitos'; AF: 'Beskerm die seleksie teen effekte'),
    (EN: 'Remove protection from the selected area'; PL: 'Usuń ochronę z zaznaczonego obszaru'; CS: 'Odebrat ochranu z výběru';
     FR: 'Retirer la protection de la sélection'; DE: 'Schutz des ausgewählten Bereichs aufheben'; IT: 'Rimuovi la protezione dalla selezione';
     ES: 'Quitar la protección del área seleccionada'; PT: 'Remover a proteção da área selecionada'; AF: 'Verwyder beskerming van die gekose gebied'),
    (EN: 'Shows protected areas with diagonal red overlay'; PL: 'Pokazuje obszary chronione czerwonym ukośnym wzorem'; CS: 'Zobrazuje chráněné oblasti červeným šikmým překryvem';
     FR: 'Affiche les zones protégées avec un calque rouge en diagonale'; DE: 'Zeigt geschützte Bereiche mit rotem Diagonalraster an'; IT: 'Mostra le aree protette con una sovrapposizione rossa diagonale';
     ES: 'Muestra las áreas protegidas con una trama roja diagonal'; PT: 'Mostra as áreas protegidas com uma sobreposição vermelha diagonal'; AF: 'Wys beskermde gebiede met ''n diagonale rooi oorlegk'),
    (EN: 'Remove all protected areas'; PL: 'Usuń wszystkie obszary chronione'; CS: 'Odebrat ochranu ze všech oblastí';
     FR: 'Supprimer toutes les zones protégées'; DE: 'Alle geschützten Bereiche entfernen'; IT: 'Rimuovi tutte le aree protette';
     ES: 'Quitar todas las áreas protegidas'; PT: 'Remover todas as áreas protegidas'; AF: 'Verwyder alle beskermde gebiede'),
    (EN: 'Brush crosshair:'; PL: 'Celownik pędzla:'; CS: 'Křížek štětce:';
     FR: 'Réticule du pinceau :'; DE: 'Pinsel-Fadenkreuz:'; IT: 'Mirino del pennello:';
     ES: 'Punto de mira del pincel:'; PT: 'Retículo do pincel:'; AF: 'Kwas-kruisdraad:'),
    (EN: 'Circle outline'; PL: 'Kontur okręgu'; CS: 'Obrys kruhu';
     FR: 'Contour de cercle'; DE: 'Kreisumriss'; IT: 'Contorno del cerchio';
     ES: 'Contorno del círculo'; PT: 'Contorno do círculo'; AF: 'Sirkelbuitelyn'),
    (EN: 'Crosshair (precise)'; PL: 'Krzyżyk (precyzyjny)'; CS: 'Křížek (přesný)';
     FR: 'Réticule (précis)'; DE: 'Fadenkreuz (präzise)'; IT: 'Mirino (preciso)';
     ES: 'Punto de mira (preciso)'; PT: 'Retículo (preciso)'; AF: 'Kruisdraad (presies)'),
    (EN: 'Show crosshair in brush outline'; PL: 'Pokaż krzyżyk w konturze pędzla'; CS: 'Zobrazit křížek v obrysu štětce';
     FR: 'Afficher le réticule dans le contour du pinceau'; DE: 'Fadenkreuz im Pinselumriss anzeigen'; IT: 'Mostra il mirino nel contorno del pennello';
     ES: 'Mostrar el punto de mira en el contorno del pincel'; PT: 'Mostrar o retículo no contorno do pincel'; AF: 'Wys kruisdraad in kwasbuitelyn'),
    (EN: 'Perspective correction...'; PL: 'Korekta perspektywy...'; CS: 'Korekce perspektivy...';
     FR: 'Correction de la perspective...'; DE: 'Perspektivkorrektur...'; IT: 'Correzione prospettiva...';
     ES: 'Corrección de perspectiva...'; PT: 'Correção de perspetiva...'; AF: 'Perspektiefkorreksie...'),
    (EN: 'Perspective correction'; PL: 'Korekta perspektywy'; CS: 'Korekce perspektivy';
     FR: 'Correction de la perspective'; DE: 'Perspektivkorrektur'; IT: 'Correzione prospettiva';
     ES: 'Corrección de perspectiva'; PT: 'Correção de perspetiva'; AF: 'Perspektiefkorreksie'),
    (EN: 'Correct converging lines - drag 4 corners'; PL: 'Poprawia zbieżność linii przez przeciąganie 4 narożników'; CS: 'Opravte sbíhavé linie - přetáhněte 4 rohy';
     FR: 'Corrigez les lignes convergentes - faites glisser les 4 coins'; DE: 'Konvergierende Linien korrigieren - 4 Ecken ziehen'; IT: 'Correggi le linee convergenti - trascina i 4 angoli';
     ES: 'Corrige las líneas convergentes - arrastra los 4 vértices'; PT: 'Corrija as linhas convergentes - arraste os 4 cantos'; AF: 'Korrigeer konvergerende lyne - sleep 4 hoeke'),
    (EN: 'Drag the four corners onto the rectangle edges'; PL: 'Przeciągnij cztery narożniki na krawędzie prostokąta'; CS: 'Přetáhněte čtyři rohy na okraje obdélníku';
     FR: 'Faites glisser les quatre coins sur les bords du rectangle'; DE: 'Ziehen Sie die vier Ecken auf die Rechteckkanten'; IT: 'Trascina i quattro angoli sui bordi del rettangolo';
     ES: 'Arrastra los cuatro vértices a los bordes del rectángulo'; PT: 'Arraste os quatro cantos para as margens do retângulo'; AF: 'Sleep die vier hoeke na die reghoek se rande'),
    (EN: 'Follow shape (0-100):'; PL: 'Podążanie za kształtem (0–100):'; CS: 'Sledování tvaru (0–100):';
     FR: 'Suivi des formes (0–100) :'; DE: 'Formfolge (0–100):'; IT: 'Segui la forma (0–100):';
     ES: 'Seguir la forma (0–100):'; PT: 'Seguir a forma (0–100):'; AF: 'Volg vorm (0–100):'),
    (EN: 'Line raster...'; PL: 'Raster liniowy...'; CS: 'Liniový rastr...';
     FR: 'Trame linéaire...'; DE: 'Linienraster...'; IT: 'Retino a linee...';
     ES: 'Trama de líneas...'; PT: 'Trama de linhas...'; AF: 'Lynraster...'),
    (EN: 'Line raster - lines of varying thickness'; PL: 'Raster liniowy — linie o zmiennej grubości'; CS: 'Liniový rastr - linie proměnné tloušťky';
     FR: 'Trame linéaire - lignes à épaisseur variable'; DE: 'Linienraster - Linien mit variabler Stärke'; IT: 'Retino a linee - linee di spessore variabile';
     ES: 'Trama de líneas - líneas de grosor variable'; PT: 'Trama de linhas - linhas de espessura variável'; AF: 'Lynraster - lyne met wisselende dikte'),
    (EN: 'Line raster'; PL: 'Raster liniowy'; CS: 'Liniový rastr';
     FR: 'Trame linéaire'; DE: 'Linienraster'; IT: 'Retino a linee';
     ES: 'Trama de líneas'; PT: 'Trama de linhas'; AF: 'Lynraster'),
    (EN: 'Pattern rasters'; PL: 'Rastry wzorkowe'; CS: 'Vzorové rastry';
     FR: 'Trames à motifs'; DE: 'Musterraster'; IT: 'Retini a motivo';
     ES: 'Tramas de patrón'; PT: 'Tramas de padrão'; AF: 'Patroonrasters'),
    (EN: 'Image from dice...'; PL: 'Obraz z kostek do gry...'; CS: 'Obraz z kostek...';
     FR: 'Image à partir de dés...'; DE: 'Bild aus Würfeln...'; IT: 'Immagine da dadi...';
     ES: 'Imagen con dados...'; PT: 'Imagem com dados...'; AF: 'Beeld uit dobbelstene...'),
    (EN: 'Image from dice'; PL: 'Obraz z kostek do gry'; CS: 'Obraz z kostek';
     FR: 'Image à partir de dés'; DE: 'Bild aus Würfeln'; IT: 'Immagine da dadi';
     ES: 'Imagen con dados'; PT: 'Imagem com dados'; AF: 'Beeld uit dobbelstene'),
    (EN: 'Cell size (24-64 px):'; PL: 'Rozmiar komórki (24–64 px):'; CS: 'Velikost buňky (24–64 px):';
     FR: 'Taille de la cellule (24–64 px) :'; DE: 'Zellengröße (24–64 px):'; IT: 'Dimensione cella (24–64 px):';
     ES: 'Tamaño de celda (24–64 px):'; PT: 'Tamanho da célula (24–64 px):'; AF: 'Selgrootte (24–64 px):'),
    (EN: 'Number of dice:'; PL: 'Liczba kostek:'; CS: 'Počet kostek:';
     FR: 'Nombre de dés :'; DE: 'Anzahl Würfel:'; IT: 'Numero di dadi:';
     ES: 'Número de dados:'; PT: 'Número de dados:'; AF: 'Aantal dobbelstene:'),
    (EN: 'Cross raster...'; PL: 'Raster krzyżowy...'; CS: 'Křížový rastr...';
     FR: 'Trame croisée...'; DE: 'Kreuzraster...'; IT: 'Retino incrociato...';
     ES: 'Trama cruzada...'; PT: 'Retícula cruzada...'; AF: 'Kruisraster...'),
    (EN: 'Cross raster'; PL: 'Raster krzyżowy'; CS: 'Křížový rastr';
     FR: 'Trame croisée'; DE: 'Kreuzraster'; IT: 'Retino incrociato';
     ES: 'Trama cruzada'; PT: 'Retícula cruzada'; AF: 'Kruisraster'),
    (EN: 'Maximum line thickness (1-64):'; PL: 'Maksymalna grubość linii (1–64):'; CS: 'Maximální tloušťka čar (1–64):';
     FR: 'Épaisseur maximale des traits (1–64) :'; DE: 'Maximale Linienstärke (1–64):'; IT: 'Spessore massimo linee (1–64):';
     ES: 'Grosor máximo de línea (1–64):'; PT: 'Espessura máxima da linha (1–64):'; AF: 'Maksimum lynbreedte (1–64):'),
    (EN: 'Line angle 1 (0-179°):'; PL: 'Kąt linii 1 (0–179°):'; CS: 'Úhel čáry 1 (0–179°):';
     FR: 'Angle du trait 1 (0–179°) :'; DE: 'Linienwinkel 1 (0–179°):'; IT: 'Angolo linea 1 (0–179°):';
     ES: 'Ángulo de línea 1 (0–179°):'; PT: 'Ângulo da linha 1 (0–179°):'; AF: 'Lynhoek 1 (0–179°):'),
    (EN: 'Line angle 2 (0-179°):'; PL: 'Kąt linii 2 (0–179°):'; CS: 'Úhel čáry 2 (0–179°):';
     FR: 'Angle du trait 2 (0–179°) :'; DE: 'Linienwinkel 2 (0–179°):'; IT: 'Angolo linea 2 (0–179°):';
     ES: 'Ángulo de línea 2 (0–179°):'; PT: 'Ângulo da linha 2 (0–179°):'; AF: 'Lynhoek 2 (0–179°):'),
    (EN: 'Dot raster...'; PL: 'Raster punktowy...'; CS: 'Tečkovaný rastr...';
     FR: 'Trame à points...'; DE: 'Punktraster...'; IT: 'Retino a punti...';
     ES: 'Trama de puntos...'; PT: 'Retícula de pontos...'; AF: 'Puntraster...'),
    (EN: 'Dot raster'; PL: 'Raster punktowy'; CS: 'Tečkovaný rastr';
     FR: 'Trame à points'; DE: 'Punktraster'; IT: 'Retino a punti';
     ES: 'Trama de puntos'; PT: 'Retícula de pontos'; AF: 'Puntraster'),
    (EN: 'Dot screen angle (0-45°):'; PL: 'Kąt siatki punktów (0–45°):'; CS: 'Úhel tečkové sítě (0–45°):';
     FR: 'Angle de la trame (0–45°) :'; DE: 'Punktrasterwinkel (0–45°):'; IT: 'Angolo retino a punti (0–45°):';
     ES: 'Ángulo de la trama (0–45°):'; PT: 'Ângulo da retícula (0–45°):'; AF: 'Puntrasterhoek (0–45°):'),
    (EN: 'Maximum dot size (10-100%):'; PL: 'Maksymalny rozmiar punktu (10–100%):'; CS: 'Maximální velikost tečky (10–100 %):';
     FR: 'Taille maximale des points (10–100 %) :'; DE: 'Maximale Punktgröße (10–100 %):'; IT: 'Dimensione massima dei punti (10–100%):';
     ES: 'Tamaño máximo del punto (10–100 %):'; PT: 'Tamanho máximo do ponto (10–100%):'; AF: 'Maksimum puntgrootte (10–100%):'),
    (EN: 'Tone curve (30-300, 100 = linear):'; PL: 'Krzywa tonalna (30–300, 100 = liniowa):'; CS: 'Tónová křivka (30–300, 100 = lineární):';
     FR: 'Courbe tonale (30–300, 100 = linéaire) :'; DE: 'Tonkurve (30–300, 100 = linear):'; IT: 'Curva tonale (30–300, 100 = lineare):';
     ES: 'Curva tonal (30–300, 100 = lineal):'; PT: 'Curva tonal (30–300, 100 = linear):'; AF: 'Toonkurwe (30–300, 100 = lineêr):'),
    (EN: 'Edge smoothing (0.0-2.0 px):'; PL: 'Wygładzenie krawędzi (0,0–2,0 px):'; CS: 'Vyhlazení hran (0,0–2,0 px):';
     FR: 'Lissage des bords (0,0–2,0 px) :'; DE: 'Kantenglättung (0,0–2,0 px):'; IT: 'Smussatura dei bordi (0,0–2,0 px):';
     ES: 'Suavizado de bordes (0,0–2,0 px):'; PT: 'Suavização das bordas (0,0–2,0 px):'; AF: 'Randgladmaking (0,0–2,0 px):'),
    (EN: 'Cross raster - two line sets at adjustable angles'; PL: 'Raster krzyżowy — dwa zestawy linii pod regulowanymi kątami'; CS: 'Křížový rastr - dva soubory čar nastavitelných úhlů';
     FR: 'Trame croisée - deux jeux de traits à angles réglables'; DE: 'Kreuzraster - zwei Linienscharen mit einstellbaren Winkeln'; IT: 'Retino incrociato - due set di linee con angoli regolabili';
     ES: 'Trama cruzada - dos conjuntos de líneas con ángulos ajustables'; PT: 'Retícula cruzada - dois conjuntos de linhas com ângulos ajustáveis'; AF: 'Kruisraster - twee stelle lyne met verstelbare hoeke'),
    (EN: 'Dot raster - rotated dot screen with tone curve'; PL: 'Raster punktowy — obrócona siatka punktów z krzywą tonalną'; CS: 'Tečkovaný rastr - pootočená tečková síť s tónovou křivkou';
     FR: 'Trame à points - trame de points pivotée avec courbe tonale'; DE: 'Punktraster - gedrehtes Punktraster mit Tonkurve'; IT: 'Retino a punti - retino a punti ruotato con curva tonale';
     ES: 'Trama de puntos - trama de puntos girada con curva tonal'; PT: 'Retícula de pontos - retícula de pontos rotada com curva tonal'; AF: 'Puntraster - geroteerde puntrooster met toonkurwe'),
    (EN: 'Poisson raster...'; PL: 'Raster Poissona...'; CS: 'Poissonův rastr...';
     FR: 'Trame de Poisson...'; DE: 'Poisson-Raster...'; IT: 'Retino di Poisson...';
     ES: 'Trama de Poisson...'; PT: 'Retícula de Poisson...'; AF: 'Poisson-raster...'),
    (EN: 'Poisson raster'; PL: 'Raster Poissona'; CS: 'Poissonův rastr';
     FR: 'Trame de Poisson'; DE: 'Poisson-Raster'; IT: 'Retino di Poisson';
     ES: 'Trama de Poisson'; PT: 'Retícula de Poisson'; AF: 'Poisson-raster'),
    (EN: 'Poisson dots (experimental)'; PL: 'Punkty Poissona (eksperymentalne)'; CS: 'Poissonovy body (experimentální)';
     FR: 'Points de Poisson (expérimental)'; DE: 'Poisson-Punkte (experimentell)'; IT: 'Punti di Poisson (sperimentale)';
     ES: 'Puntos de Poisson (experimental)'; PT: 'Pontos de Poisson (experimental)'; AF: 'Poisson-punte (eksperimenteel)'),
    (EN: 'Dot size (% of short side):'; PL: 'Wielkość kropki (% krótszego boku):'; CS: 'Velikost tečky (% kratší strany):';
     FR: 'Taille du point (% du petit côté) :'; DE: 'Punktgröße (% der kurzen Seite):'; IT: 'Dimensione del punto (% del lato corto):';
     ES: 'Tamaño del punto (% del lado corto):'; PT: 'Tamanho do ponto (% do lado menor):'; AF: 'Puntgrootte (% van die kort sy):'),
    (EN: 'Tone curve (10-500, 100 = linear):'; PL: 'Krzywa tonalna (10–500, 100 = liniowa):'; CS: 'Tónová křivka (10–500, 100 = lineární):';
     FR: 'Courbe tonale (10–500, 100 = linéaire) :'; DE: 'Tonkurve (10–500, 100 = linear):'; IT: 'Curva tonale (10–500, 100 = lineare):';
     ES: 'Curva tonal (10–500, 100 = lineal):'; PT: 'Curva tonal (10–500, 100 = linear):'; AF: 'Toonkurwe (10–500, 100 = lineêr):'),
    (EN: 'Poisson raster - scattered dots using Poisson distribution'; PL: 'Raster Poissona — rozproszone kropki w rozkładzie Poissona'; CS: 'Poissonův rastr - rozptýlené tečky v Poissonově rozdělení';
     FR: 'Trame de Poisson - points dispersés selon une loi de Poisson'; DE: 'Poisson-Raster - verstreute Punkte nach Poisson-Verteilung'; IT: 'Retino di Poisson - punti sparsi con distribuzione di Poisson';
     ES: 'Trama de Poisson - puntos dispersos con distribución de Poisson'; PT: 'Retícula de Poisson - pontos dispersos com distribuição de Poisson'; AF: 'Poisson-raster - verstrooide kolletjies met Poisson-verspreiding'),
    (EN: 'Comic...'; PL: 'Komiks...'; CS: 'Komiks...';
     FR: 'Bande dessinée...'; DE: 'Comic...'; IT: 'Fumetto...';
     ES: 'Cómic...'; PT: 'Banda desenhada...'; AF: 'Strokiesprent...'),
    (EN: 'Comic'; PL: 'Komiks'; CS: 'Komiks';
     FR: 'Bande dessinée'; DE: 'Comic'; IT: 'Fumetto';
     ES: 'Cómic'; PT: 'Banda desenhada'; AF: 'Strokiesprent'),
    (EN: 'Comic - posterised colours with bold outlines'; PL: 'Komiks — posteryzowane kolory z wyraźnymi obrysami'; CS: 'Komiks - posterizované barvy s výraznými obrysy';
     FR: 'Bande dessinée - couleurs postérisées avec contours marqués'; DE: 'Comic - posterisierte Farben mit kräftigen Konturen'; IT: 'Fumetto - colori posterizzati con contorni marcati';
     ES: 'Cómic - colores posterizados con contornos marcados'; PT: 'Banda desenhada - cores posterizadas com contornos marcados'; AF: 'Strokiesprent - geposteriseerde kleure met vet lyne'),
    (EN: 'Style'; PL: 'Styl'; CS: 'Styl';
     FR: 'Style'; DE: 'Stil'; IT: 'Stile';
     ES: 'Estilo'; PT: 'Estilo'; AF: 'Styl'),
    (EN: 'Cartoon'; PL: 'Kreskówka'; CS: 'Kreslený film';
     FR: 'Dessin animé'; DE: 'Cartoon'; IT: 'Cartone animato';
     ES: 'Dibujo animado'; PT: 'Desenho animado'; AF: 'Spotprent'),
    (EN: 'Old print'; PL: 'Stary druk'; CS: 'Starý tisk';
     FR: 'Vieille impression'; DE: 'Alter Druck'; IT: 'Stampa antica';
     ES: 'Impresión antigua'; PT: 'Impressão antiga'; AF: 'Ou druk'),
    (EN: 'Newspaper'; PL: 'Gazeta'; CS: 'Noviny';
     FR: 'Journal'; DE: 'Zeitung'; IT: 'Giornale';
     ES: 'Periódico'; PT: 'Jornal'; AF: 'Koerant'),
    (EN: 'PRL – soft'; PL: 'PRL — łagodny'; CS: 'PRL – jemný';
     FR: 'PRL – doux'; DE: 'PRL – weich'; IT: 'PRL – morbido';
     ES: 'PRL – suave'; PT: 'PRL – suave'; AF: 'PRL – sag'),
    (EN: 'PRL – halftone'; PL: 'PRL — raster'; CS: 'PRL – rastr';
     FR: 'PRL – trame'; DE: 'PRL – Raster'; IT: 'PRL – retino';
     ES: 'PRL – trama'; PT: 'PRL – retícula'; AF: 'PRL – raster'),
    (EN: 'Ben-Day – black'; PL: 'Ben-Day — czerń'; CS: 'Ben-Day – černá';
     FR: 'Ben-Day – noir'; DE: 'Ben-Day – Schwarz'; IT: 'Ben-Day – nero';
     ES: 'Ben-Day – negro'; PT: 'Ben-Day – preto'; AF: 'Ben-Day – swart'),
    (EN: 'Ben-Day – colour'; PL: 'Ben-Day — kolor'; CS: 'Ben-Day – barva';
     FR: 'Ben-Day – couleur'; DE: 'Ben-Day – Farbe'; IT: 'Ben-Day – colore';
     ES: 'Ben-Day – color'; PT: 'Ben-Day – cor'; AF: 'Ben-Day – kleur'),
    (EN: 'Pop art - colour'; PL: 'Pop-art — kolor'; CS: 'Pop-art – barevný';
     FR: 'Pop art – couleur'; DE: 'Pop-Art – Farbe'; IT: 'Pop art – colore';
     ES: 'Pop art – color'; PT: 'Pop art – cor'; AF: 'Pop-art – kleur'),
    (EN: 'Brown (faded)'; PL: 'Brązowy (spełznięty)'; CS: 'Hnědá (vybledlá)';
     FR: 'Brun (délavé)'; DE: 'Braun (verblasst)'; IT: 'Marrone (sbiadito)';
     ES: 'Marrón (desvaído)'; PT: 'Castanho (desbotado)'; AF: 'Bruin (verbleik)'),
    (EN: 'Colour distribution'; PL: 'Rozkład barw'; CS: 'Rozložení barev';
     FR: 'Répartition des couleurs'; DE: 'Farbverteilung'; IT: 'Distribuzione dei colori';
     ES: 'Distribución de colores'; PT: 'Distribuição de cores'; AF: 'Kleurverspreiding'),
    (EN: 'Equalisation'; PL: 'Wyrównanie'; CS: 'Vyrovnání';
     FR: 'Égalisation'; DE: 'Entzerrung'; IT: 'Equalizzazione';
     ES: 'Ecualización'; PT: 'Equalização'; AF: 'Egalisering'),
    (EN: 'No equalisation'; PL: 'Bez wyrównania'; CS: 'Bez vyrovnání';
     FR: 'Sans égalisation'; DE: 'Keine Entzerrung'; IT: 'Nessuna equalizzazione';
     ES: 'Sin ecualización'; PT: 'Sem equalização'; AF: 'Geen egalisering'),
    (EN: 'Equalise RGB channels'; PL: 'Wyrównaj kanały RGB'; CS: 'Vyrovnat kanály RGB';
     FR: 'Égaliser les canaux RVB'; DE: 'RGB-Kanäle entzerren'; IT: 'Equalizza i canali RGB';
     ES: 'Ecualizar canales RGB'; PT: 'Equalizar canais RGB'; AF: 'Egaliseer RGB-kanale'),
    (EN: 'Equalise brightness'; PL: 'Wyrównaj jasność'; CS: 'Vyrovnat jas';
     FR: 'Égaliser la luminosité'; DE: 'Helligkeit entzerren'; IT: 'Equalizza la luminosità';
     ES: 'Ecualizar el brillo'; PT: 'Equalizar a luminosidade'; AF: 'Egaliseer helderheid'),
    (EN: 'Swap A and B'; PL: 'Zamień A i B'; CS: 'Prohodit A a B';
     FR: 'Inverser A et B'; DE: 'A und B tauschen'; IT: 'Scambia A e B';
     ES: 'Intercambiar A y B'; PT: 'Trocar A e B'; AF: 'Ruil A en B om'),
    (EN: 'Difference'; PL: 'Różnica'; CS: 'Rozdíl';
     FR: 'Différence'; DE: 'Differenz'; IT: 'Differenza';
     ES: 'Diferencia'; PT: 'Diferença'; AF: 'Verskil'),
    (EN: 'All supported'; PL: 'Wszystkie obsługiwane'; CS: 'Všechny podporované';
     FR: 'Tous les formats pris en charge'; DE: 'Alle unterstützten Formate'; IT: 'Tutti i formati supportati';
     ES: 'Todos los formatos compatibles'; PT: 'Todos os formatos suportados'; AF: 'Alle ondersteunde formate'),
    (EN: 'Not an IFF file.'; PL: 'To nie jest plik IFF.'; CS: 'Nejde o soubor IFF.';
     FR: 'Ce n’est pas un fichier IFF.'; DE: 'Keine IFF-Datei.'; IT: 'Non è un file IFF.';
     ES: 'No es un archivo IFF.'; PT: 'Não é um ficheiro IFF.'; AF: 'Nie ''n IFF-lêer nie.'),
    (EN: 'Not an IFF ILBM file.'; PL: 'To nie jest plik IFF ILBM.'; CS: 'Nejde o soubor IFF ILBM.';
     FR: 'Ce n’est pas un fichier IFF ILBM.'; DE: 'Keine IFF-ILBM-Datei.'; IT: 'Non è un file IFF ILBM.';
     ES: 'No es un archivo IFF ILBM.'; PT: 'Não é um ficheiro IFF ILBM.'; AF: 'Nie ''n IFF-ILBM-lêer nie.'),
    (EN: 'Invalid ILBM header (BMHD).'; PL: 'Nieprawidłowy nagłówek ILBM (BMHD).'; CS: 'Neplatná hlavička ILBM (BMHD).';
     FR: 'En-tête ILBM non valide (BMHD).'; DE: 'Ungültiger ILBM-Header (BMHD).'; IT: 'Intestazione ILBM non valida (BMHD).';
     ES: 'Encabezado ILBM no válido (BMHD).'; PT: 'Cabeçalho ILBM inválido (BMHD).'; AF: 'Ongeldige ILBM-kopstuk (BMHD).'),
    (EN: 'Invalid ILBM dimensions.'; PL: 'Nieprawidłowe wymiary obrazu ILBM.'; CS: 'Neplatné rozměry ILBM.';
     FR: 'Dimensions ILBM non valides.'; DE: 'Ungültige ILBM-Abmessungen.'; IT: 'Dimensioni ILBM non valide.';
     ES: 'Dimensiones ILBM no válidas.'; PT: 'Dimensões ILBM inválidas.'; AF: 'Ongeldige ILBM-afmetings.'),
    (EN: 'ILBM image has no BODY chunk.'; PL: 'Obraz ILBM nie ma bloku BODY.'; CS: 'Obrázek ILBM nemá blok BODY.';
     FR: 'L’image ILBM n’a pas de bloc BODY.'; DE: 'ILBM-Bild hat keinen BODY-Block.'; IT: 'L’immagine ILBM non ha il blocco BODY.';
     ES: 'La imagen ILBM no tiene bloque BODY.'; PT: 'A imagem ILBM não tem bloco BODY.'; AF: 'ILBM-beeld het geen BODY-blok nie.'),
    (EN: 'Unsupported ILBM compression.'; PL: 'Nieobsługiwana kompresja ILBM.'; CS: 'Nepodporovaná komprese ILBM.';
     FR: 'Compression ILBM non prise en charge.'; DE: 'Nicht unterstützte ILBM-Komprimierung.'; IT: 'Compressione ILBM non supportata.';
     ES: 'Compresión ILBM no compatible.'; PT: 'Compressão ILBM não suportada.'; AF: 'Nie-ondersteunde ILBM-kompressie.'),
    (EN: 'File not found: %s'; PL: 'Nie znaleziono pliku: %s'; CS: 'Soubor nenalezen: %s';
     FR: 'Fichier introuvable : %s'; DE: 'Datei nicht gefunden: %s'; IT: 'File non trovato: %s';
     ES: 'Archivo no encontrado: %s'; PT: 'Ficheiro não encontrado: %s'; AF: 'Lêer nie gevind nie: %s'),
    (EN: 'Cannot load: %s'; PL: 'Nie można wczytać: %s'; CS: 'Nelze načíst: %s';
     FR: 'Impossible de charger : %s'; DE: 'Laden nicht möglich: %s'; IT: 'Impossibile caricare: %s';
     ES: 'No se puede cargar: %s'; PT: 'Não é possível carregar: %s'; AF: 'Kan nie laai nie: %s'),
    (EN: 'Undo steps:'; PL: 'Kroki Cofnij:'; CS: 'Kroky Zpět:';
     FR: 'Étapes d’annulation :'; DE: 'Rückgängig-Schritte:'; IT: 'Passaggi di annullamento:';
     ES: 'Pasos de deshacer:'; PT: 'Passos de anulação:'; AF: 'Ontdoen-stappe:'),
    (EN: 'Unlimited'; PL: 'Bez limitu'; CS: 'Bez omezení';
     FR: 'Illimité'; DE: 'Unbegrenzt'; IT: 'Illimitato';
     ES: 'Ilimitado'; PT: 'Ilimitado'; AF: 'Onbeperk'),
    (EN: 'Select protected area'; PL: 'Zaznacz obszar chroniony'; CS: 'Vybrat chráněnou oblast';
     FR: 'Sélectionner la zone protégée'; DE: 'Geschützten Bereich auswählen'; IT: 'Seleziona area protetta';
     ES: 'Seleccionar área protegida'; PT: 'Selecionar área protegida'; AF: 'Kies beskermde gebied'),
    (EN: 'Make the protected area a selection again'; PL: 'Zamień obszar chroniony z powrotem w zaznaczenie'; CS: 'Převést chráněnou oblast zpět na výběr';
     FR: 'Retransformer la zone protégée en sélection'; DE: 'Geschützten Bereich wieder in eine Auswahl umwandeln'; IT: 'Trasforma di nuovo l’area protetta in selezione';
     ES: 'Convertir de nuevo el área protegida en selección'; PT: 'Converter novamente a área protegida em seleção'; AF: 'Maak die beskermde gebied weer ''n seleksie'),
    (EN: 'Deselect'; PL: 'Usuń zaznaczenie'; CS: 'Zrušit výběr';
     FR: 'Désélectionner'; DE: 'Auswahl aufheben'; IT: 'Deseleziona';
     ES: 'Deseleccionar'; PT: 'Desmarcar seleção'; AF: 'Verwyder seleksie'),
    (EN: 'Tile size'; PL: 'Rozmiar kafelka'; CS: 'Velikost dlaždice';
     FR: 'Taille des tuiles'; DE: 'Kachelgröße'; IT: 'Dimensione tessera';
     ES: 'Tamaño del mosaico'; PT: 'Tamanho do ladrilho'; AF: 'Teëlgrootte'),
    (EN: 'Tiles horizontally:'; PL: 'Kafelków w poziomie:'; CS: 'Dlaždic vodorovně:';
     FR: 'Tuiles horizontales :'; DE: 'Kacheln horizontal:'; IT: 'Tessere in orizzontale:';
     ES: 'Mosaicos en horizontal:'; PT: 'Ladrilhos na horizontal:'; AF: 'Teëls horisontaal:'),
    (EN: 'Threshold...'; PL: 'Próg...'; CS: 'Práh...';
     FR: 'Seuil…'; DE: 'Schwellwert...'; IT: 'Soglia...';
     ES: 'Umbral...'; PT: 'Limiar...'; AF: 'Drempel...'),
    (EN: 'Threshold - sharp B&W contrast'; PL: 'Próg — ostry, czarno-biały kontrast'; CS: 'Práh - ostrý ČB kontrast';
     FR: 'Seuil - fort contraste noir et blanc'; DE: 'Schwellwert - scharfer S/W-Kontrast'; IT: 'Soglia - forte contrasto in bianco e nero';
     ES: 'Umbral - fuerte contraste en blanco y negro'; PT: 'Limiar - forte contraste a preto e branco'; AF: 'Drempel - sterk swart-en-wit-kontras'),
    (EN: 'Simplification:'; PL: 'Uproszczenie:'; CS: 'Zjednodušení:';
     FR: 'Simplification :'; DE: 'Vereinfachung:'; IT: 'Semplificazione:';
     ES: 'Simplificación:'; PT: 'Simplificação:'; AF: 'Vereenvoudiging:'),
    (EN: 'Linocut - large shapes with smooth cut edges'; PL: 'Linoryt — duże płaszczyzny o gładkich krawędziach cięcia'; CS: 'Linoryt - velké plochy s hladkými okraji řezu';
     FR: 'Linogravure - grands aplats aux bords de coupe lisses'; DE: 'Linolschnitt - große Flächen mit glatten Schnittkanten'; IT: 'Linoleografia - grandi campiture con bordi di taglio lisci';
     ES: 'Linograbado - grandes superficies con bordes de corte suaves'; PT: 'Linogravura - grandes áreas com arestas de corte suaves'; AF: 'Linosnee - groot vlakke met gladde snyrande'),
    (EN: 'Use the graphics card where possible'; PL: 'Korzystaj z karty graficznej tam, gdzie to możliwe'; CS: 'Používat grafickou kartu, kde je to možné';
     FR: 'Utiliser la carte graphique lorsque c''est possible'; DE: 'Grafikkarte nutzen, wo möglich'; IT: 'Usa la scheda grafica dove possibile';
     ES: 'Usar la tarjeta gráfica cuando sea posible'; PT: 'Usar a placa gráfica sempre que possível'; AF: 'Gebruik die grafiese kaart waar moontlik'),
    (EN: 'Raster CMYK'; PL: 'Raster CMYK'; CS: 'Rastr CMYK';
     FR: 'Trame CMJN'; DE: 'CMYK-Raster'; IT: 'Retino CMYK';
     ES: 'Trama CMYK'; PT: 'Retícula CMYK'; AF: 'CMYK-raster'),
    (EN: 'MagicWB palette (8 colours)'; PL: 'Paleta MagicWB (8 kolorów)'; CS: 'MagicWB paleta (8 barev)';
     FR: 'Palette MagicWB (8 couleurs)'; DE: 'MagicWB-Palette (8 Farben)'; IT: 'Tavolozza MagicWB (8 colori)';
     ES: 'Paleta MagicWB (8 colores)'; PT: 'Paleta MagicWB (8 cores)'; AF: 'MagicWB-palet (8 kleure)'),
    (EN: 'Graphics card:'; PL: 'Karta graficzna:'; CS: 'Grafická karta:';
     FR: 'Carte graphique :'; DE: 'Grafikkarte:'; IT: 'Scheda grafica:';
     ES: 'Tarjeta gráfica:'; PT: 'Placa gráfica:'; AF: 'Grafiese kaart:'),
    (EN: 'No hardware video encoder (video encoded by the processor)'; PL: 'Brak sprzętowego kodera wideo (wideo kodowane przez procesor)'; CS: 'Žádný hardwarový video kodér (video kóduje procesor)';
     FR: 'Aucun encodeur vidéo matériel (vidéo encodée par le processeur)'; DE: 'Kein Hardware-Videoencoder (Video wird vom Prozessor codiert)'; IT: 'Nessun codificatore video hardware (video codificato dal processore)';
     ES: 'Sin codificador de vídeo por hardware (vídeo codificado por el procesador)'; PT: 'Sem codificador de vídeo por hardware (vídeo codificado pelo processador)'; AF: 'Geen hardeware-video-enkodeerder nie (video deur die verwerker geënkodeer)'),
    (EN: 'processor'; PL: 'procesor'; CS: 'procesor';
     FR: 'processeur'; DE: 'Prozessor'; IT: 'processore';
     ES: 'procesador'; PT: 'processador'; AF: 'verwerker'),
    (EN: 'graphics card'; PL: 'karta graficzna'; CS: 'grafická karta';
     FR: 'carte graphique'; DE: 'Grafikkarte'; IT: 'scheda grafica';
     ES: 'tarjeta gráfica'; PT: 'placa gráfica'; AF: 'grafiese kaart'),
    (EN: 'in use'; PL: 'używana'; CS: 'používaná';
     FR: 'utilisée'; DE: 'verwendet'; IT: 'in uso';
     ES: 'en uso'; PT: 'em uso'; AF: 'in gebruik'),
    (EN: 'Original (no downscaling)'; PL: 'Oryginał (bez zmniejszania)'; CS: 'Originál (bez zmenšení)';
     FR: 'Original (sans réduction)'; DE: 'Original (ohne Verkleinerung)'; IT: 'Originale (senza riduzione)';
     ES: 'Original (sin reducción)'; PT: 'Original (sem redução)'; AF: 'Oorspronklik (sonder verkleining)'),
    (EN: 'Watermark...'; PL: 'Znak wodny...'; CS: 'Vodoznak...';
     FR: 'Filigrane…'; DE: 'Wasserzeichen...'; IT: 'Filigrana...';
     ES: 'Marca de agua...'; PT: 'Marca d''água...'; AF: 'Watermerk...'),
    (EN: 'Watermark'; PL: 'Znak wodny'; CS: 'Vodoznak';
     FR: 'Filigrane'; DE: 'Wasserzeichen'; IT: 'Filigrana';
     ES: 'Marca de agua'; PT: 'Marca d''água'; AF: 'Watermerk'),
    (EN: 'Text'; PL: 'Tekst'; CS: 'Text';
     FR: 'Texte'; DE: 'Text'; IT: 'Testo';
     ES: 'Texto'; PT: 'Texto'; AF: 'Teks'),
    (EN: 'Logo (PNG image)'; PL: 'Logo (obraz PNG)'; CS: 'Logo (obrázek PNG)';
     FR: 'Logo (image PNG)'; DE: 'Logo (PNG-Bild)'; IT: 'Logo (immagine PNG)';
     ES: 'Logotipo (imagen PNG)'; PT: 'Logótipo (imagem PNG)'; AF: 'Logo (PNG-beeld)'),
    (EN: 'Text colour...'; PL: 'Kolor tekstu...'; CS: 'Barva textu...';
     FR: 'Couleur du texte…'; DE: 'Textfarbe...'; IT: 'Colore del testo...';
     ES: 'Color del texto...'; PT: 'Cor do texto...'; AF: 'Tekskleur...'),
    (EN: 'Position:'; PL: 'Położenie:'; CS: 'Umístění:';
     FR: 'Position :'; DE: 'Position:'; IT: 'Posizione:';
     ES: 'Posición:'; PT: 'Posição:'; AF: 'Posisie:'),
    (EN: 'Repeat across the whole photo'; PL: 'Powtórz na całym zdjęciu'; CS: 'Opakovat přes celou fotografii';
     FR: 'Répéter sur toute la photo'; DE: 'Über das ganze Foto wiederholen'; IT: 'Ripeti su tutta la foto';
     ES: 'Repetir en toda la foto'; PT: 'Repetir em toda a foto'; AF: 'Herhaal oor die hele foto'),
    (EN: 'Margin:'; PL: 'Margines:'; CS: 'Okraj:';
     FR: 'Marge :'; DE: 'Rand:'; IT: 'Margine:';
     ES: 'Margen:'; PT: 'Margem:'; AF: 'Kantlyn:'),
    (EN: 'Shadow under text'; PL: 'Cień pod tekstem'; CS: 'Stín pod textem';
     FR: 'Ombre sous le texte'; DE: 'Schatten unter dem Text'; IT: 'Ombra sotto il testo';
     ES: 'Sombra bajo el texto'; PT: 'Sombra sob o texto'; AF: 'Skaduwee onder teks'),
    (EN: 'The logo file could not be loaded.'; PL: 'Nie udało się wczytać pliku logo.'; CS: 'Soubor loga se nepodařilo načíst.';
     FR: 'Impossible de charger le fichier du logo.'; DE: 'Die Logodatei konnte nicht geladen werden.'; IT: 'Impossibile caricare il file del logo.';
     ES: 'No se pudo cargar el archivo del logotipo.'; PT: 'Não foi possível carregar o ficheiro do logótipo.'; AF: 'Die logo-lêer kon nie gelaai word nie.'),
    (EN: 'Top centre'; PL: 'Środek u góry'; CS: 'Nahoře uprostřed';
     FR: 'Haut centre'; DE: 'Oben Mitte'; IT: 'In alto al centro';
     ES: 'Arriba centro'; PT: 'Topo centro'; AF: 'Bo middel'),
    (EN: 'Middle-left'; PL: 'Środek z lewej'; CS: 'Uprostřed vlevo';
     FR: 'Milieu gauche'; DE: 'Mitte links'; IT: 'Al centro a sinistra';
     ES: 'Centro izquierda'; PT: 'Centro esquerda'; AF: 'Middel links'),
    (EN: 'Centre'; PL: 'Środek'; CS: 'Uprostřed';
     FR: 'Centre'; DE: 'Mitte'; IT: 'Al centro';
     ES: 'Centro'; PT: 'Centro'; AF: 'Middel'),
    (EN: 'Middle-right'; PL: 'Środek z prawej'; CS: 'Uprostřed vpravo';
     FR: 'Milieu droite'; DE: 'Mitte rechts'; IT: 'Al centro a destra';
     ES: 'Centro derecha'; PT: 'Centro direita'; AF: 'Middel regs'),
    (EN: 'Bottom centre'; PL: 'Środek u dołu'; CS: 'Dole uprostřed';
     FR: 'Bas centre'; DE: 'Unten Mitte'; IT: 'In basso al centro';
     ES: 'Abajo centro'; PT: 'Fundo centro'; AF: 'Onder middel'),
    (EN: 'Next photo'; PL: 'Następne zdjęcie'; CS: 'Další fotografie';
     FR: 'Photo suivante'; DE: 'Nächstes Foto'; IT: 'Foto successiva';
     ES: 'Foto siguiente'; PT: 'Fotografia seguinte'; AF: 'Volgende foto'),
    (EN: 'Previous photo'; PL: 'Poprzednie zdjęcie'; CS: 'Předchozí fotografie';
     FR: 'Photo précédente'; DE: 'Vorheriges Foto'; IT: 'Foto precedente';
     ES: 'Foto anterior'; PT: 'Fotografia anterior'; AF: 'Vorige foto'),
    (EN: 'Open the next photo in this folder'; PL: 'Otwórz następne zdjęcie z tego folderu'; CS: 'Otevřít další fotografii z této složky';
     FR: 'Ouvrir la photo suivante de ce dossier'; DE: 'Nächstes Foto aus diesem Ordner öffnen'; IT: 'Apri la foto successiva di questa cartella';
     ES: 'Abrir la foto siguiente de esta carpeta'; PT: 'Abrir a fotografia seguinte desta pasta'; AF: 'Maak die volgende foto in hierdie gids oop'),
    (EN: 'Open the previous photo in this folder'; PL: 'Otwórz poprzednie zdjęcie z tego folderu'; CS: 'Otevřít předchozí fotografii z této složky';
     FR: 'Ouvrir la photo précédente de ce dossier'; DE: 'Vorheriges Foto aus diesem Ordner öffnen'; IT: 'Apri la foto precedente di questa cartella';
     ES: 'Abrir la foto anterior de esta carpeta'; PT: 'Abrir a fotografia anterior desta pasta'; AF: 'Maak die vorige foto in hierdie gids oop'),
    (EN: 'Sample away from the corner'; PL: 'Próbka w oddaleniu od narożnika'; CS: 'Vzorek v odstupu od rohu';
     FR: 'Échantillon à distance du coin'; DE: 'Probe im Abstand zur Ecke'; IT: 'Campione a distanza dall''angolo';
     ES: 'Muestra alejada de la esquina'; PT: 'Amostra afastada do canto'; AF: 'Monster weg van die hoek'),
    (EN: 'Distance:'; PL: 'Odległość:'; CS: 'Vzdálenost:';
     FR: 'Distance :'; DE: 'Abstand:'; IT: 'Distanza:';
     ES: 'Distancia:'; PT: 'Distância:'; AF: 'Afstand:'),
    (EN: 'Barrel'; PL: 'Beczka'; CS: 'Soudek';
     FR: 'Barillet'; DE: 'Tonne'; IT: 'Barilotto';
     ES: 'Barril'; PT: 'Barril'; AF: 'Vat'),
    (EN: 'Pincushion'; PL: 'Poduszka'; CS: 'Poduška';
     FR: 'Coussinet'; DE: 'Kissen'; IT: 'Cuscinetto';
     ES: 'Cojín'; PT: 'Almofada'; AF: 'Kussing'),
    (EN: 'Hole'; PL: 'Otwór'; CS: 'Otvor';
     FR: 'Trou'; DE: 'Loch'; IT: 'Foro';
     ES: 'Agujero'; PT: 'Orifício'; AF: 'Gat'),
    (EN: 'Rotation'; PL: 'Obrót'; CS: 'Otočení';
     FR: 'Rotation'; DE: 'Drehung'; IT: 'Rotazione';
     ES: 'Rotación'; PT: 'Rotação'; AF: 'Rotasie'),
    (EN: 'Inside out'; PL: 'Na lewą stronę'; CS: 'Naruby';
     FR: 'Retourné'; DE: 'Umgekehrt'; IT: 'Al rovescio';
     ES: 'Del revés'; PT: 'Do avesso'; AF: 'Binne na buite'),
    (EN: 'Fisheye...'; PL: 'Rybie oko...'; CS: 'Rybí oko...';
     FR: 'Œil-de-poisson…'; DE: 'Fischauge...'; IT: 'Occhio di pesce...';
     ES: 'Ojo de pez...'; PT: 'Olho de peixe...'; AF: 'Visoog...'),
    (EN: 'Fisheye'; PL: 'Rybie oko'; CS: 'Rybí oko';
     FR: 'Œil-de-poisson'; DE: 'Fischauge'; IT: 'Occhio di pesce';
     ES: 'Ojo de pez'; PT: 'Olho de peixe'; AF: 'Visoog'),
    (EN: 'Fisheye - bulge the middle of the photo'; PL: 'Rybie oko — uwypukla środek zdjęcia'; CS: 'Rybí oko - vyboulí střed fotografie';
     FR: 'Œil-de-poisson - bombe le centre de la photo'; DE: 'Fischauge - wölbt die Bildmitte'; IT: 'Occhio di pesce - gonfia il centro della foto';
     ES: 'Ojo de pez - abomba el centro de la foto'; PT: 'Olho de peixe - abaula o centro da fotografia'; AF: 'Visoog - bol die middel van die foto uit'),
    (EN: 'Circle'; PL: 'Koło'; CS: 'Kruh';
     FR: 'Cercle'; DE: 'Kreis'; IT: 'Cerchio';
     ES: 'Círculo'; PT: 'Círculo'; AF: 'Sirkel'),
    (EN: 'Red eye removal'; PL: 'Usuwanie czerwonych oczu'; CS: 'Odstranění červených očí';
     FR: 'Suppression des yeux rouges'; DE: 'Rote Augen entfernen'; IT: 'Rimozione occhi rossi';
     ES: 'Eliminación de ojos rojos'; PT: 'Remoção de olhos vermelhos'; AF: 'Verwyder rooi oë'),
    (EN: 'Select one eye or both eyes first. The program will find the red pupils itself.'; PL: 'Zaznacz najpierw oko albo oboje oczu. Program sam znajdzie czerwone źrenice.'; CS: 'Nejprve vyberte jedno oko nebo obě oči. Program sám najde červené zornice.';
     FR: 'Sélectionnez d''abord un œil ou les deux yeux. Le programme trouvera lui-même les pupilles rouges.'; DE: 'Wählen Sie zuerst ein Auge oder beide Augen aus. Das Programm findet die roten Pupillen selbst.'; IT: 'Seleziona prima un occhio o entrambi gli occhi. Il programma troverà da solo le pupille rosse.';
     ES: 'Selecciona primero un ojo o los dos ojos. El programa encontrará por sí solo las pupilas rojas.'; PT: 'Selecione primeiro um olho ou os dois olhos. O programa encontrará sozinho as pupilas vermelhas.'; AF: 'Kies eers een oog of albei oë. Die program sal self die rooi pupille vind.'),
    (EN: 'Brightening (0-100):'; PL: 'Rozjaśnienie (0–100):'; CS: 'Zesvětlení (0-100):';
     FR: 'Éclaircissement (0-100) :'; DE: 'Aufhellung (0-100):'; IT: 'Schiarimento (0-100):';
     ES: 'Aclarado (0-100):'; PT: 'Clareamento (0-100):'; AF: 'Verheldering (0-100):'),
    (EN: 'Memory: %s free'; PL: 'Pamięć: %s wolne'; CS: 'Paměť: %s volné';
     FR: 'Mémoire : %s libre'; DE: 'Speicher: %s frei'; IT: 'Memoria: %s libera';
     ES: 'Memoria: %s libre'; PT: 'Memória: %s livre'; AF: 'Geheue: %s vry'),
    (EN: 'Not enough memory - oldest undo steps removed: %d'; PL: 'Za mało pamięci — usunięte najstarsze kroki cofania: %d'; CS: 'Nedostatek paměti – odstraněny nejstarší kroky Zpět: %d';
     FR: 'Mémoire insuffisante – étapes Annuler les plus anciennes supprimées : %d'; DE: 'Zu wenig Speicher – älteste Rückgängig-Schritte entfernt: %d'; IT: 'Memoria insufficiente – rimossi i passi Annulla più vecchi: %d';
     ES: 'Memoria insuficiente – eliminados los pasos Deshacer más antiguos: %d'; PT: 'Memória insuficiente – removidos os passos Anular mais antigos: %d'; AF: 'Te min geheue – oudste Ontdoen-stappe verwyder: %d'),
    (EN: 'Compare two images...'; PL: 'Porównanie dwóch obrazów...'; CS: 'Porovnat dva obrázky...';
     FR: 'Comparer deux images...'; DE: 'Zwei Bilder vergleichen...'; IT: 'Confronta due immagini...';
     ES: 'Comparar dos imágenes...'; PT: 'Comparar duas imagens...'; AF: 'Vergelyk twee beelde...'),
    (EN: 'Compare two images'; PL: 'Porównanie dwóch obrazów'; CS: 'Porovnat dva obrázky';
     FR: 'Comparer deux images'; DE: 'Zwei Bilder vergleichen'; IT: 'Confronta due immagini';
     ES: 'Comparar dos imágenes'; PT: 'Comparar duas imagens'; AF: 'Vergelyk twee beelde'),
    (EN: 'Left image:'; PL: 'Lewy obraz:'; CS: 'Levý obrázek:';
     FR: 'Image de gauche :'; DE: 'Linkes Bild:'; IT: 'Immagine sinistra:';
     ES: 'Imagen izquierda:'; PT: 'Imagem esquerda:'; AF: 'Linkerbeeld:'),
    (EN: 'Right image:'; PL: 'Prawy obraz:'; CS: 'Pravý obrázek:';
     FR: 'Image de droite :'; DE: 'Rechtes Bild:'; IT: 'Immagine destra:';
     ES: 'Imagen derecha:'; PT: 'Imagem direita:'; AF: 'Regterbeeld:'),
    (EN: 'Swap'; PL: 'Zamień'; CS: 'Prohodit';
     FR: 'Inverser'; DE: 'Tauschen'; IT: 'Scambia';
     ES: 'Intercambiar'; PT: 'Trocar'; AF: 'Ruil'),
    (EN: 'Use embedded colour profiles (ICC)'; PL: 'Używaj osadzonych profili kolorów (ICC)'; CS: 'Používat vložené barevné profily (ICC)';
     FR: 'Utiliser les profils de couleur intégrés (ICC)'; DE: 'Eingebettete Farbprofile verwenden (ICC)'; IT: 'Usa i profili colore incorporati (ICC)';
     ES: 'Usar perfiles de color incrustados (ICC)'; PT: 'Usar perfis de cor incorporados (ICC)'; AF: 'Gebruik ingebedde kleurprofiele (ICC)'),
    (EN: 'Converts files with an embedded RGB, CMYK or greyscale colour profile to sRGB when opening. Files without a profile are not affected.'; PL: 'Przy otwieraniu przelicza do sRGB pliki z osadzonym profilem kolorów RGB, CMYK lub skali szarości. Pliki bez profilu pozostają bez zmian.'; CS: 'Při otevírání převádí do sRGB soubory s vloženým barevným profilem RGB, CMYK nebo odstínů šedi. Soubory bez profilu zůstávají beze změny.';
     FR: 'À l''ouverture, convertit en sRGB les fichiers avec un profil de couleur intégré RVB, CMJN ou niveaux de gris. Les fichiers sans profil ne sont pas modifiés.'; DE: 'Wandelt Dateien mit eingebettetem RGB-, CMYK- oder Graustufen-Farbprofil beim Öffnen in sRGB um. Dateien ohne Profil bleiben unverändert.'; IT: 'All''apertura converte in sRGB i file con un profilo colore incorporato RGB, CMYK o scala di grigi. I file senza profilo non vengono modificati.';
     ES: 'Al abrir, convierte a sRGB los archivos con un perfil de color incrustado RGB, CMYK o de escala de grises. Los archivos sin perfil no se modifican.'; PT: 'Ao abrir, converte para sRGB os ficheiros com um perfil de cor incorporado RGB, CMYK ou de tons de cinzento. Os ficheiros sem perfil não são alterados.'; AF: 'Skakel lêers met ''n ingebedde RGB-, CMYK- of grysskaal-kleurprofiel by oopmaak na sRGB om. Lêers sonder ''n profiel bly onveranderd.'),
    (EN: 'Converted to sRGB'; PL: 'Przekonwertowano do sRGB'; CS: 'Převedeno do sRGB';
     FR: 'Converti en sRGB'; DE: 'In sRGB umgewandelt'; IT: 'Convertito in sRGB';
     ES: 'Convertido a sRGB'; PT: 'Convertido para sRGB'; AF: 'Na sRGB omgeskakel'),
    (EN: 'Embedded profile not applied'; PL: 'Osadzony profil nie został zastosowany'; CS: 'Vložený profil nebyl použit';
     FR: 'Profil intégré non appliqué'; DE: 'Eingebettetes Profil nicht angewendet'; IT: 'Profilo incorporato non applicato';
     ES: 'Perfil incrustado no aplicado'; PT: 'Perfil incorporado não aplicado'; AF: 'Ingebedde profiel nie toegepas nie'),
    (EN: 'Keep photo information (date, camera, location)'; PL: 'Zachowaj informacje o zdjęciu (data, aparat, miejsce)'; CS: 'Zachovat informace o fotografii (datum, fotoaparát, místo)';
     FR: 'Conserver les informations de la photo (date, appareil, lieu)'; DE: 'Fotoinformationen beibehalten (Datum, Kamera, Ort)'; IT: 'Mantieni le informazioni della foto (data, fotocamera, luogo)';
     ES: 'Conservar la información de la foto (fecha, cámara, ubicación)'; PT: 'Manter as informações da fotografia (data, câmara, local)'; AF: 'Behou foto-inligting (datum, kamera, ligging)'),
    (EN: 'Remove location (GPS)'; PL: 'Usuń lokalizację (GPS)'; CS: 'Odstranit polohu (GPS)';
     FR: 'Supprimer la localisation (GPS)'; DE: 'Standort entfernen (GPS)'; IT: 'Rimuovi la posizione (GPS)';
     ES: 'Eliminar la ubicación (GPS)'; PT: 'Remover a localização (GPS)'; AF: 'Verwyder ligging (GPS)'),
    (EN: 'JPEG save error'; PL: 'Błąd zapisu JPEG'; CS: 'Chyba uložení JPEG';
     FR: 'Erreur d’enregistrement JPEG'; DE: 'Fehler beim Speichern von JPEG'; IT: 'Errore di salvataggio JPEG';
     ES: 'Error al guardar JPEG'; PT: 'Erro ao guardar JPEG'; AF: 'Fout by die stoor van JPEG'),
    (EN: 'The output folder must be different from the source folder.'; PL: 'Folder docelowy musi być inny niż folder źródłowy.'; CS: 'Výstupní složka musí být jiná než zdrojová složka.';
     FR: 'Le dossier de sortie doit être différent du dossier source.'; DE: 'Der Zielordner muss sich vom Quellordner unterscheiden.'; IT: 'La cartella di destinazione deve essere diversa dalla cartella sorgente.';
     ES: 'La carpeta de destino debe ser distinta de la carpeta de origen.'; PT: 'A pasta de destino tem de ser diferente da pasta de origem.'; AF: 'Die uitvoervouer moet van die bronvouer verskil.'),
    (EN: '%d files in the output folder will be overwritten. Continue?'; PL: 'Liczba plików w folderze docelowym, które zostaną nadpisane: %d. Kontynuować?'; CS: 'Počet souborů ve výstupní složce, které budou přepsány: %d. Pokračovat?';
     FR: 'Nombre de fichiers du dossier de sortie qui seront remplacés : %d. Continuer ?'; DE: 'Anzahl der Dateien im Zielordner, die überschrieben werden: %d. Fortfahren?'; IT: 'Numero di file nella cartella di destinazione che verranno sovrascritti: %d. Continuare?';
     ES: 'Número de archivos de la carpeta de destino que se sobrescribirán: %d. ¿Continuar?'; PT: 'Número de ficheiros na pasta de destino que serão sobrescritos: %d. Continuar?'; AF: 'Aantal lêers in die uitvoervouer wat oorskryf sal word: %d. Gaan voort?'),
    (EN: 'In %s format, erased areas will be saved as white. Continue?'; PL: 'W formacie %s wymazane miejsca zostaną zapisane jako białe. Kontynuować?'; CS: 'Ve formátu %s budou vymazaná místa uložena jako bílá. Pokračovat?';
     FR: 'Au format %s, les zones effacées seront enregistrées en blanc. Continuer ?'; DE: 'Im Format %s werden radierte Bereiche weiß gespeichert. Fortfahren?'; IT: 'Nel formato %s le aree cancellate verranno salvate in bianco. Continuare?';
     ES: 'En formato %s, las zonas borradas se guardarán en blanco. ¿Continuar?'; PT: 'No formato %s, as áreas apagadas serão guardadas a branco. Continuar?'; AF: 'In %s-formaat word uitgeveegde areas as wit gestoor. Gaan voort?'),
    (EN: 'WebP save error'; PL: 'Błąd zapisu WebP'; CS: 'Chyba uložení WebP';
     FR: 'Erreur d’enregistrement WebP'; DE: 'Fehler beim Speichern von WebP'; IT: 'Errore di salvataggio WebP';
     ES: 'Error al guardar WebP'; PT: 'Erro ao guardar WebP'; AF: 'Fout by die stoor van WebP'),
    (EN: 'The clipboard does not contain an image.'; PL: 'Schowek nie zawiera obrazu.'; CS: 'Schránka neobsahuje obrázek.';
     FR: 'Le presse-papiers ne contient pas d’image.'; DE: 'Die Zwischenablage enthält kein Bild.'; IT: 'Gli appunti non contengono alcuna immagine.';
     ES: 'El portapapeles no contiene ninguna imagen.'; PT: 'A área de transferência não contém nenhuma imagem.'; AF: 'Die knipbord bevat nie ''n beeld nie.'),
    (EN: 'Print preview...'; PL: 'Podgląd wydruku...'; CS: 'Náhled tisku...';
     FR: 'Aperçu d’impression…'; DE: 'Druckvorschau...'; IT: 'Anteprima di stampa...';
     ES: 'Vista previa de impresión...'; PT: 'Pré-visualização de impressão...'; AF: 'Drukvoorskou...'),
    (EN: 'Print preview'; PL: 'Podgląd wydruku'; CS: 'Náhled tisku';
     FR: 'Aperçu d’impression'; DE: 'Druckvorschau'; IT: 'Anteprima di stampa';
     ES: 'Vista previa de impresión'; PT: 'Pré-visualização de impressão'; AF: 'Drukvoorskou'),
    (EN: 'Show print preview'; PL: 'Pokaż podgląd wydruku'; CS: 'Zobrazit náhled tisku';
     FR: 'Afficher l’aperçu d’impression'; DE: 'Druckvorschau anzeigen'; IT: 'Mostra anteprima di stampa';
     ES: 'Mostrar vista previa de impresión'; PT: 'Mostrar pré-visualização de impressão'; AF: 'Wys drukvoorskou'),
    (EN: 'Printing profile:'; PL: 'Profil druku:'; CS: 'Tiskový profil:';
     FR: 'Profil d’impression :'; DE: 'Druckprofil:'; IT: 'Profilo di stampa:';
     ES: 'Perfil de impresión:'; PT: 'Perfil de impressão:'; AF: 'Drukprofiel:'),
    (EN: 'Highlight out-of-gamut colours in grey'; PL: 'Zaznacz na szaro kolory poza gamą druku'; CS: 'Zvýraznit šedě barvy mimo gamut tisku';
     FR: 'Signaler en gris les couleurs hors gamme d’impression'; DE: 'Farben außerhalb des Druckfarbraums grau markieren'; IT: 'Evidenzia in grigio i colori fuori gamma di stampa';
     ES: 'Resaltar en gris los colores fuera de la gama de impresión'; PT: 'Destacar a cinzento as cores fora da gama de impressão'; AF: 'Merk kleure buite die drukgamma grys'),
    (EN: 'On-screen colours are converted through the selected printing profile. The file on disk is not changed.'; PL: 'Kolory na ekranie są przeliczone przez wybrany profil druku. Plik na dysku się nie zmienia.'; CS: 'Barvy na obrazovce jsou přepočteny podle vybraného tiskového profilu. Soubor na disku se nemění.';
     FR: 'Les couleurs à l’écran sont converties avec le profil d’impression choisi. Le fichier sur le disque n’est pas modifié.'; DE: 'Die Farben auf dem Bildschirm werden mit dem gewählten Druckprofil umgerechnet. Die Datei auf dem Datenträger wird nicht verändert.'; IT: 'I colori sullo schermo vengono convertiti con il profilo di stampa scelto. Il file sul disco non viene modificato.';
     ES: 'Los colores en pantalla se convierten con el perfil de impresión elegido. El archivo en el disco no se modifica.'; PT: 'As cores no ecrã são convertidas com o perfil de impressão escolhido. O ficheiro no disco não é alterado.'; AF: 'Kleure op die skerm word deur die gekose drukprofiel omgeskakel. Die lêer op die skyf word nie verander nie.'),
    (EN: 'File name, size, number of colours and camera:'; PL: 'Nazwa pliku, rozmiar, liczba kolorów i aparat:'; CS: 'Název souboru, velikost, počet barev a fotoaparát:';
     FR: 'Nom du fichier, taille, nombre de couleurs et appareil photo :'; DE: 'Dateiname, Größe, Anzahl der Farben und Kamera:'; IT: 'Nome del file, dimensione, numero di colori e fotocamera:';
     ES: 'Nombre del archivo, tamaño, número de colores y cámara:'; PT: 'Nome do ficheiro, tamanho, número de cores e câmara:'; AF: 'Lêernaam, grootte, aantal kleure en kamera:'),
    (EN: 'Haze removal...'; PL: 'Usuwanie mgły...'; CS: 'Odstranění oparu...';
     FR: 'Suppression du voile…'; DE: 'Dunst entfernen...'; IT: 'Rimozione foschia...';
     ES: 'Eliminación de neblina...'; PT: 'Remoção de névoa...'; AF: 'Verwyder waas...'),
    (EN: 'Haze removal'; PL: 'Usuwanie mgły'; CS: 'Odstranění oparu';
     FR: 'Suppression du voile'; DE: 'Dunst entfernen'; IT: 'Rimozione foschia';
     ES: 'Eliminación de neblina'; PT: 'Remoção de névoa'; AF: 'Verwyder waas'),
    (EN: 'Remove haze — restores blacks where glare has veiled the photo'; PL: 'Usuwa mgłę — przywraca czerń tam, gdzie zdjęcie zasnuła poświata'; CS: 'Odstranit opar — vrací černou tam, kde snímek zahalil odlesk';
     FR: 'Supprimer le voile — rétablit les noirs là où un reflet voile la photo'; DE: 'Dunst entfernen — stellt Schwarz dort wieder her, wo Streulicht das Foto verschleiert'; IT: 'Rimuovi foschia — ripristina i neri dove un riflesso vela la foto';
     ES: 'Eliminar neblina — recupera los negros donde un reflejo vela la foto'; PT: 'Remover névoa — recupera os pretos onde um reflexo vela a foto'; AF: 'Verwyder waas — herstel swart waar skittering die foto versluier'),
    (EN: 'One above the other'; PL: 'Jeden pod drugim'; CS: 'Pod sebou';
     FR: 'L’un au-dessus de l’autre'; DE: 'Übereinander'; IT: 'Uno sopra l’altro';
     ES: 'Uno encima del otro'; PT: 'Um por cima do outro'; AF: 'Een bo die ander'),
    (EN: 'Common height: at most %d px'; PL: 'Wspólna wysokość: najwyżej %d px'; CS: 'Společná výška: nejvýše %d px';
     FR: 'Hauteur commune : %d px au maximum'; DE: 'Gemeinsame Höhe: höchstens %d px'; IT: 'Altezza comune: al massimo %d px';
     ES: 'Altura común: como máximo %d px'; PT: 'Altura comum: no máximo %d px'; AF: 'Gemeenskaplike hoogte: hoogstens %d px'),
    (EN: 'Common width: at most %d px'; PL: 'Wspólna szerokość: najwyżej %d px'; CS: 'Společná šířka: nejvýše %d px';
     FR: 'Largeur commune : %d px au maximum'; DE: 'Gemeinsame Breite: höchstens %d px'; IT: 'Larghezza comune: al massimo %d px';
     ES: 'Anchura común: como máximo %d px'; PT: 'Largura comum: no máximo %d px'; AF: 'Gemeenskaplike breedte: hoogstens %d px'),
    (EN: 'Risograph...'; PL: 'Risografia...'; CS: 'Risograf...';
     FR: 'Risographie…'; DE: 'Risografie...'; IT: 'Risografia...';
     ES: 'Risografía...'; PT: 'Risografia...'; AF: 'Risografie...'),
    (EN: 'Risograph — spot inks printed layer by layer'; PL: 'Risografia — druk farbami warstwa po warstwie'; CS: 'Risograf — tisk přímými barvami vrstvu po vrstvě';
     FR: 'Risographie — encres d’accompagnement imprimées couche par couche'; DE: 'Risografie — Schmuckfarben Schicht für Schicht gedruckt'; IT: 'Risografia — inchiostri spot stampati strato per strato';
     ES: 'Risografía — tintas planas impresas capa por capa'; PT: 'Risografia — tintas especiais impressas camada a camada'; AF: 'Risografie — steunkleure laag vir laag gedruk'),
    (EN: 'Passes:'; PL: 'Przebiegi:'; CS: 'Průchody:';
     FR: 'Passages :'; DE: 'Durchgänge:'; IT: 'Passaggi:';
     ES: 'Pasadas:'; PT: 'Passagens:'; AF: 'Deurgange:'),
    (EN: 'Add pass'; PL: 'Dodaj przebieg'; CS: 'Přidat průchod';
     FR: 'Ajouter un passage'; DE: 'Durchgang hinzufügen'; IT: 'Aggiungi passaggio';
     ES: 'Añadir pasada'; PT: 'Adicionar passagem'; AF: 'Voeg deurgang by'),
    (EN: 'Move up'; PL: 'W górę'; CS: 'Nahoru';
     FR: 'Monter'; DE: 'Nach oben'; IT: 'Sposta su';
     ES: 'Subir'; PT: 'Mover para cima'; AF: 'Skuif op'),
    (EN: 'Move down'; PL: 'W dół'; CS: 'Dolů';
     FR: 'Descendre'; DE: 'Nach unten'; IT: 'Sposta giù';
     ES: 'Bajar'; PT: 'Mover para baixo'; AF: 'Skuif af'),
    (EN: 'Photo'; PL: 'Zdjęcie'; CS: 'Foto';
     FR: 'Photo'; DE: 'Foto'; IT: 'Foto';
     ES: 'Foto'; PT: 'Foto'; AF: 'Foto'),
    (EN: 'Line'; PL: 'Kreska'; CS: 'Kresba';
     FR: 'Trait'; DE: 'Strich'; IT: 'Tratto';
     ES: 'Trazo'; PT: 'Traço'; AF: 'Lyn'),
    (EN: 'Screen:'; PL: 'Raster:'; CS: 'Rastr:';
     FR: 'Trame :'; DE: 'Raster:'; IT: 'Retino:';
     ES: 'Trama:'; PT: 'Retícula:'; AF: 'Raster:'),
    (EN: 'None'; PL: 'Brak'; CS: 'Žádný';
     FR: 'Aucune'; DE: 'Keiner'; IT: 'Nessuno';
     ES: 'Ninguna'; PT: 'Nenhuma'; AF: 'Geen'),
    (EN: 'Coarse (53 LPI)'; PL: 'Gruby (53 LPI)'; CS: 'Hrubý (53 LPI)';
     FR: 'Grossière (53 LPI)'; DE: 'Grob (53 LPI)'; IT: 'Grossolano (53 LPI)';
     ES: 'Gruesa (53 LPI)'; PT: 'Grossa (53 LPI)'; AF: 'Grof (53 LPI)'),
    (EN: 'Fine (106 LPI)'; PL: 'Drobny (106 LPI)'; CS: 'Jemný (106 LPI)';
     FR: 'Fine (106 LPI)'; DE: 'Fein (106 LPI)'; IT: 'Fine (106 LPI)';
     ES: 'Fina (106 LPI)'; PT: 'Fina (106 LPI)'; AF: 'Fyn (106 LPI)'),
    (EN: 'Density:'; PL: 'Gęstość:'; CS: 'Hustota:';
     FR: 'Densité :'; DE: 'Dichte:'; IT: 'Densità:';
     ES: 'Densidad:'; PT: 'Densidade:'; AF: 'Digtheid:'),
    (EN: 'Scanning level:'; PL: 'Poziom skanowania:'; CS: 'Úroveň skenování:';
     FR: 'Niveau de numérisation :'; DE: 'Scanstufe:'; IT: 'Livello di scansione:';
     ES: 'Nivel de escaneo:'; PT: 'Nível de digitalização:'; AF: 'Skandeervlak:'),
    (EN: 'Current appearance'; PL: 'Bieżący wygląd'; CS: 'Aktuální vzhled';
     FR: 'Aspect actuel'; DE: 'Aktuelles Aussehen'; IT: 'Aspetto attuale';
     ES: 'Aspecto actual'; PT: 'Aspeto atual'; AF: 'Huidige voorkoms'),
    (EN: 'File from disk'; PL: 'Plik z dysku'; CS: 'Soubor z disku';
     FR: 'Fichier sur disque'; DE: 'Datei vom Datenträger'; IT: 'File dal disco';
     ES: 'Archivo del disco'; PT: 'Ficheiro do disco'; AF: 'Lêer vanaf skyf'),
    (EN: 'Copy %d'; PL: 'Egzemplarz %d'; CS: 'Výtisk %d';
     FR: 'Exemplaire %d'; DE: 'Exemplar %d'; IT: 'Copia %d';
     ES: 'Copia %d'; PT: 'Exemplar %d'; AF: 'Kopie %d'),
    (EN: 'Next copy'; PL: 'Następny egzemplarz'; CS: 'Další výtisk';
     FR: 'Exemplaire suivant'; DE: 'Nächstes Exemplar'; IT: 'Copia successiva';
     ES: 'Siguiente copia'; PT: 'Exemplar seguinte'; AF: 'Volgende kopie'),
    (EN: 'Black ink'; PL: 'Czarna'; CS: 'Černá';
     FR: 'Noire'; DE: 'Schwarz'; IT: 'Nero';
     ES: 'Negra'; PT: 'Preta'; AF: 'Swart'),
    (EN: 'Blue ink'; PL: 'Niebieska'; CS: 'Modrá';
     FR: 'Bleue'; DE: 'Blau'; IT: 'Blu';
     ES: 'Azul'; PT: 'Azul'; AF: 'Blou'),
    (EN: 'Cobalt ink'; PL: 'Kobaltowa'; CS: 'Kobaltová';
     FR: 'Bleu cobalt'; DE: 'Kobaltblau'; IT: 'Blu cobalto';
     ES: 'Azul cobalto'; PT: 'Azul-cobalto'; AF: 'Kobaltblou'),
    (EN: 'Navy ink'; PL: 'Granatowa'; CS: 'Námořnická modrá';
     FR: 'Bleu marine'; DE: 'Marineblau'; IT: 'Blu navy';
     ES: 'Azul marino'; PT: 'Azul-marinho'; AF: 'Vlootblou'),
    (EN: 'Bright red ink'; PL: 'Jasnoczerwona'; CS: 'Jasně červená';
     FR: 'Rouge vif'; DE: 'Hellrot'; IT: 'Rosso brillante';
     ES: 'Rojo vivo'; PT: 'Vermelho vivo'; AF: 'Helderrooi'),
    (EN: 'Warm red ink'; PL: 'Ciepła czerwień'; CS: 'Teplá červená';
     FR: 'Rouge chaud'; DE: 'Warmrot'; IT: 'Rosso caldo';
     ES: 'Rojo cálido'; PT: 'Vermelho quente'; AF: 'Warm rooi'),
    (EN: 'Dark red ink'; PL: 'Ciemnoczerwona'; CS: 'Tmavě červená';
     FR: 'Rouge foncé'; DE: 'Dunkelrot'; IT: 'Rosso scuro';
     ES: 'Rojo oscuro'; PT: 'Vermelho-escuro'; AF: 'Donkerrooi'),
    (EN: 'Burgundy ink'; PL: 'Bordowa'; CS: 'Vínová';
     FR: 'Bordeaux'; DE: 'Weinrot'; IT: 'Bordeaux';
     ES: 'Burdeos'; PT: 'Bordô'; AF: 'Wynrooi'),
    (EN: 'Fluorescent pink ink'; PL: 'Fluo różowa'; CS: 'Fluorescenční růžová';
     FR: 'Rose fluo'; DE: 'Neonpink'; IT: 'Rosa fluo';
     ES: 'Rosa flúor'; PT: 'Rosa fluorescente'; AF: 'Fluoresserende pienk'),
    (EN: 'Fluorescent orange ink'; PL: 'Fluo pomarańczowa'; CS: 'Fluorescenční oranžová';
     FR: 'Orange fluo'; DE: 'Neonorange'; IT: 'Arancione fluo';
     ES: 'Naranja flúor'; PT: 'Laranja fluorescente'; AF: 'Fluoresserende oranje'),
    (EN: 'Orange ink'; PL: 'Pomarańczowa'; CS: 'Oranžová';
     FR: 'Orange'; DE: 'Orange'; IT: 'Arancione';
     ES: 'Naranja'; PT: 'Laranja'; AF: 'Oranje'),
    (EN: 'Yellow ink'; PL: 'Żółta'; CS: 'Žlutá';
     FR: 'Jaune'; DE: 'Gelb'; IT: 'Giallo';
     ES: 'Amarilla'; PT: 'Amarela'; AF: 'Geel'),
    (EN: 'Fluorescent green ink'; PL: 'Fluo zielona'; CS: 'Fluorescenční zelená';
     FR: 'Vert fluo'; DE: 'Neongrün'; IT: 'Verde fluo';
     ES: 'Verde flúor'; PT: 'Verde fluorescente'; AF: 'Fluoresserende groen'),
    (EN: 'Green ink'; PL: 'Zielona'; CS: 'Zelená';
     FR: 'Verte'; DE: 'Grün'; IT: 'Verde';
     ES: 'Verde'; PT: 'Verde'; AF: 'Groen'),
    (EN: 'Dark green ink'; PL: 'Ciemnozielona'; CS: 'Tmavě zelená';
     FR: 'Vert foncé'; DE: 'Dunkelgrün'; IT: 'Verde scuro';
     ES: 'Verde oscuro'; PT: 'Verde-escuro'; AF: 'Donkergroen'),
    (EN: 'Teal ink'; PL: 'Morska'; CS: 'Petrolejová';
     FR: 'Bleu canard'; DE: 'Petrol'; IT: 'Verde petrolio';
     ES: 'Verde azulado'; PT: 'Azul-petróleo'; AF: 'Blougroen'),
    (EN: 'Purple ink'; PL: 'Fioletowa'; CS: 'Fialová';
     FR: 'Violette'; DE: 'Violett'; IT: 'Viola';
     ES: 'Violeta'; PT: 'Roxa'; AF: 'Pers'),
    (EN: 'Brown ink'; PL: 'Brązowa'; CS: 'Hnědá';
     FR: 'Brune'; DE: 'Braun'; IT: 'Marrone';
     ES: 'Marrón'; PT: 'Castanha'; AF: 'Bruin'),
    (EN: 'Grey ink'; PL: 'Szara'; CS: 'Šedá';
     FR: 'Grise'; DE: 'Grau'; IT: 'Grigio';
     ES: 'Gris'; PT: 'Cinzenta'; AF: 'Grys'),
    (EN: 'Gold ink'; PL: 'Złota'; CS: 'Zlatá';
     FR: 'Dorée'; DE: 'Gold'; IT: 'Oro';
     ES: 'Dorada'; PT: 'Dourada'; AF: 'Goud'),
    (EN: 'Master'; PL: 'Matryca'; CS: 'Matrice';
     FR: 'Master'; DE: 'Master'; IT: 'Matrice';
     ES: 'Máster'; PT: 'Matriz'; AF: 'Meester'),
    (EN: 'Reproduction size:'; PL: 'Skala:'; CS: 'Měřítko:';
     FR: 'Taux de reproduction :'; DE: 'Abbildungsmaßstab:'; IT: 'Rapporto di riproduzione:';
     ES: 'Tamaño de reproducción:'; PT: 'Tamanho de reprodução:'; AF: 'Reproduksiegrootte:'),
    (EN: 'Ink saving'; PL: 'Oszczędzanie farby'; CS: 'Úspora barvy';
     FR: 'Économie d’encre'; DE: 'Farbsparmodus'; IT: 'Risparmio inchiostro';
     ES: 'Ahorro de tinta'; PT: 'Poupança de tinta'; AF: 'Inkbesparing'),
    (EN: 'Drum:'; PL: 'Bęben:'; CS: 'Válec:';
     FR: 'Tambour :'; DE: 'Trommel:'; IT: 'Tamburo:';
     ES: 'Tambor:'; PT: 'Tambor:'; AF: 'Drom:'),
    (EN: 'Print position'; PL: 'Położenie druku'; CS: 'Poloha tisku';
     FR: 'Position d’impression'; DE: 'Druckposition'; IT: 'Posizione di stampa';
     ES: 'Posición de impresión'; PT: 'Posição de impressão'; AF: 'Drukposisie'),
    (EN: 'Vertical:'; PL: 'W pionie:'; CS: 'Svisle:';
     FR: 'Vertical :'; DE: 'Vertikal:'; IT: 'Verticale:';
     ES: 'Vertical:'; PT: 'Vertical:'; AF: 'Vertikaal:'),
    (EN: 'Horizontal:'; PL: 'W poziomie:'; CS: 'Vodorovně:';
     FR: 'Horizontal :'; DE: 'Horizontal:'; IT: 'Orizzontale:';
     ES: 'Horizontal:'; PT: 'Horizontal:'; AF: 'Horisontaal:'),
    (EN: 'Duo'; PL: 'Duo'; CS: 'Duo';
     FR: 'Duo'; DE: 'Duo'; IT: 'Duo';
     ES: 'Duo'; PT: 'Duo'; AF: 'Duo'),
    (EN: 'Pencil'; PL: 'Ołówek'; CS: 'Tužka';
     FR: 'Crayon'; DE: 'Bleistift'; IT: 'Matita';
     ES: 'Lápiz'; PT: 'Lápis'; AF: 'Potlood'),
    (EN: 'Separate into inks...'; PL: 'Rozdziel na farby...'; CS: 'Rozdělit na barvy...';
     FR: 'Séparer en encres...'; DE: 'In Druckfarben trennen...'; IT: 'Separa in inchiostri...';
     ES: 'Separar en tintas...'; PT: 'Separar em tintas...'; AF: 'Skei in inkte...'),
    (EN: 'Preparing files for print'; PL: 'Przygotowanie plików do druku'; CS: 'Příprava souborů k tisku';
     FR: 'Préparation des fichiers pour l’impression'; DE: 'Vorbereitung der Druckdateien'; IT: 'Preparazione dei file per la stampa';
     ES: 'Preparación de archivos para imprimir'; PT: 'Preparação de ficheiros para impressão'; AF: 'Voorbereiding van lêers vir druk'),
    (EN: 'Saved %d files in folder: %s'; PL: 'Zapisano plików: %d w folderze: %s'; CS: 'Uloženo souborů: %d do složky: %s';
     FR: 'Fichiers enregistrés : %d dans le dossier : %s'; DE: 'Gespeicherte Dateien: %d im Ordner: %s'; IT: 'File salvati: %d nella cartella: %s';
     ES: 'Archivos guardados: %d en la carpeta: %s'; PT: 'Ficheiros guardados: %d na pasta: %s'; AF: 'Lêers gestoor: %d in vouer: %s'),
    (EN: 'Show pure white and black'; PL: 'Pokaż czystą biel i czerń'; CS: 'Zobrazit čistou bílou a černou';
     FR: 'Afficher le blanc et le noir purs'; DE: 'Reines Weiß und Schwarz anzeigen'; IT: 'Mostra bianco e nero puri';
     ES: 'Mostrar blanco y negro puros'; PT: 'Mostrar branco e preto puros'; AF: 'Wys suiwer wit en swart'),
    (EN: 'Show neutral areas (green)'; PL: 'Pokaż obszary neutralne (zieleń)'; CS: 'Zobrazit neutrální oblasti (zeleně)';
     FR: 'Afficher les zones neutres (vert)'; DE: 'Neutrale Bereiche anzeigen (Grün)'; IT: 'Mostra aree neutre (verde)';
     ES: 'Mostrar zonas neutras (verde)'; PT: 'Mostrar zonas neutras (verde)'; AF: 'Wys neutrale areas (groen)'),
    (EN: 'Partial load'; PL: 'Ładowanie częściowe'; CS: 'Částečné načtení';
     FR: 'Chargement partiel'; DE: 'Teilweise laden'; IT: 'Caricamento parziale';
     ES: 'Carga parcial'; PT: 'Carregamento parcial'; AF: 'Gedeeltelike laai'),
    (EN: 'Select an area to load:'; PL: 'Wybierz obszar do wczytania:'; CS: 'Vybrat oblast k načtení:';
     FR: 'Choisir la zone à charger :'; DE: 'Bereich zum Laden wählen:'; IT: 'Seleziona l''area da caricare:';
     ES: 'Seleccionar el área que se cargará:'; PT: 'Selecionar a área a carregar:'; AF: 'Kies die area om te laai:'),
    (EN: 'Grid:'; PL: 'Siatka:'; CS: 'Mřížka:';
     FR: 'Grille :'; DE: 'Raster:'; IT: 'Griglia:';
     ES: 'Cuadrícula:'; PT: 'Grelha:'; AF: 'Rooster:'),
    (EN: 'File information'; PL: 'Informacje o pliku'; CS: 'Informace o souboru';
     FR: 'Informations sur le fichier'; DE: 'Dateiinformationen'; IT: 'Informazioni sul file';
     ES: 'Información del archivo'; PT: 'Informação do ficheiro'; AF: 'Lêerinligting'),
    (EN: 'Entire image:'; PL: 'Cały obraz:'; CS: 'Celý obrázek:';
     FR: 'Image entière :'; DE: 'Ganzes Bild:'; IT: 'Immagine intera:';
     ES: 'Imagen completa:'; PT: 'Imagem completa:'; AF: 'Hele beeld:'),
    (EN: 'Selected area:'; PL: 'Wybrany obszar:'; CS: 'Vybraná oblast:';
     FR: 'Zone sélectionnée :'; DE: 'Ausgewählter Bereich:'; IT: 'Area selezionata:';
     ES: 'Área seleccionada:'; PT: 'Área selecionada:'; AF: 'Gekose area:'),
    (EN: '%d × %d pixels, %s KB'; PL: '%d × %d pikseli, %s KB'; CS: '%d × %d pixelů, %s KB';
     FR: '%d × %d pixels, %s Ko'; DE: '%d × %d Pixel, %s KB'; IT: '%d × %d pixel, %s KB';
     ES: '%d × %d píxeles, %s KB'; PT: '%d × %d píxeis, %s KB'; AF: '%d × %d piksels, %s KB'),
    (EN: '%d-bit colour'; PL: 'Kolor %d-bitowy'; CS: '%d bitové barvy';
     FR: 'Couleurs %d bits'; DE: '%d-Bit-Farbe'; IT: 'Colore a %d bit';
     ES: 'Color de %d bits'; PT: 'Cor de %d bits'; AF: '%d-bis-kleur'),
    (EN: 'Palette (%d colours)'; PL: 'Paleta (%d kolorów)'; CS: 'Paleta (%d barev)';
     FR: 'Palette (%d couleurs)'; DE: 'Palette (%d Farben)'; IT: 'Tavolozza (%d colori)';
     ES: 'Paleta (%d colores)'; PT: 'Paleta (%d cores)'; AF: 'Palet (%d kleure)'),
    (EN: '%d × %d DPI'; PL: '%d × %d DPI'; CS: '%d × %d DPI';
     FR: '%d × %d DPI'; DE: '%d × %d DPI'; IT: '%d × %d DPI';
     ES: '%d × %d DPI'; PT: '%d × %d DPI'; AF: '%d × %d DPI'),
    (EN: '(fragment)'; PL: '(fragment)'; CS: '(výřez)';
     FR: '(fragment)'; DE: '(Ausschnitt)'; IT: '(ritaglio)';
     ES: '(fragmento)'; PT: '(fragmento)'; AF: '(fragment)'),
    (EN: 'Quick guide'; PL: 'Skrócona instrukcja'; CS: 'Stručný návod';
     FR: 'Guide rapide'; DE: 'Kurzanleitung'; IT: 'Guida rapida';
     ES: 'Guía rápida'; PT: 'Guia rápido'; AF: 'Vinnige gids'),
    (EN: 'Open the quick guide in your web browser'; PL: 'Otwórz skróconą instrukcję w przeglądarce'; CS: 'Otevřít stručný návod ve webovém prohlížeči';
     FR: 'Ouvrir le guide rapide dans le navigateur web'; DE: 'Kurzanleitung im Webbrowser öffnen'; IT: 'Apri la guida rapida nel browser web';
     ES: 'Abrir la guía rápida en el navegador web'; PT: 'Abrir o guia rápido no navegador web'; AF: 'Maak die vinnige gids in die webblaaier oop'),
    (EN: 'Graduated filter...'; PL: 'Filtr połówkowy...'; CS: 'Přechodový filtr...';
     FR: 'Filtre dégradé...'; DE: 'Grauverlaufsfilter...'; IT: 'Filtro digradante...';
     ES: 'Filtro degradado...'; PT: 'Filtro degradé...'; AF: 'Gradueerfilter...'),
    (EN: 'Graduated filter'; PL: 'Filtr połówkowy'; CS: 'Přechodový filtr';
     FR: 'Filtre dégradé'; DE: 'Grauverlaufsfilter'; IT: 'Filtro digradante';
     ES: 'Filtro degradado'; PT: 'Filtro degradé'; AF: 'Gradueerfilter'),
    (EN: 'Graduated filter - darken or tint part of the photo'; PL: 'Filtr połówkowy — przyciemnienie lub zabarwienie części zdjęcia'; CS: 'Přechodový filtr - ztmavení nebo tónování části fotografie';
     FR: 'Filtre dégradé - assombrir ou teinter une partie de la photo'; DE: 'Grauverlaufsfilter - einen Teil des Fotos abdunkeln oder tönen'; IT: 'Filtro digradante - scurisce o colora una parte della foto';
     ES: 'Filtro degradado: oscurecer o teñir parte de la foto'; PT: 'Filtro degradé - escurecer ou tingir parte da fotografia'; AF: 'Gradueerfilter - verdonker of kleur ''n deel van die foto'),
    (EN: 'Drag the line on the preview to move the transition.'; PL: 'Linię przejścia przesuwa się myszą na podglądzie.'; CS: 'Linii přechodu posunete myší v náhledu.';
     FR: 'Faites glisser la ligne sur l''aperçu pour déplacer la transition.'; DE: 'Ziehen Sie die Linie in der Vorschau, um den Übergang zu verschieben.'; IT: 'Trascina la linea nell''anteprima per spostare la transizione.';
     ES: 'Arrastre la línea en la vista previa para mover la transición.'; PT: 'Arraste a linha na pré-visualização para deslocar a transição.'; AF: 'Sleep die lyn op die voorskou om die oorgang te skuif.'),
    (EN: 'Transition softness (0-100):'; PL: 'Miękkość przejścia (0–100):'; CS: 'Měkkost přechodu (0-100):';
     FR: 'Douceur de la transition (0-100) :'; DE: 'Weichheit des Übergangs (0-100):'; IT: 'Morbidezza della transizione (0-100):';
     ES: 'Suavidad de la transición (0-100):'; PT: 'Suavidade da transição (0-100):'; AF: 'Sagtheid van oorgang (0-100):'),
    (EN: 'Direction (0-359°):'; PL: 'Kierunek (0–359°):'; CS: 'Směr (0-359°):';
     FR: 'Direction (0-359°) :'; DE: 'Richtung (0-359°):'; IT: 'Direzione (0-359°):';
     ES: 'Dirección (0-359°):'; PT: 'Direção (0-359°):'; AF: 'Rigting (0-359°):'),
    (EN: 'Top colour'; PL: 'Kolor u góry'; CS: 'Barva nahoře';
     FR: 'Couleur en haut'; DE: 'Farbe oben'; IT: 'Colore in alto';
     ES: 'Color superior'; PT: 'Cor em cima'; AF: 'Kleur bo'),
    (EN: 'Bottom colour'; PL: 'Kolor u dołu'; CS: 'Barva dole';
     FR: 'Couleur en bas'; DE: 'Farbe unten'; IT: 'Colore in basso';
     ES: 'Color inferior'; PT: 'Cor em baixo'; AF: 'Kleur onder'),
    (EN: 'No colour'; PL: 'Bez koloru'; CS: 'Bez barvy';
     FR: 'Sans couleur'; DE: 'Keine Farbe'; IT: 'Nessun colore';
     ES: 'Sin color'; PT: 'Sem cor'; AF: 'Geen kleur'),
    (EN: 'Presets:'; PL: 'Gotowe ustawienia:'; CS: 'Předvolby:';
     FR: 'Préréglages :'; DE: 'Voreinstellungen:'; IT: 'Preimpostazioni:';
     ES: 'Preajustes:'; PT: 'Predefinições:'; AF: 'Voorinstellings:'),
    (EN: 'Custom'; PL: 'Własne'; CS: 'Vlastní';
     FR: 'Personnalisé'; DE: 'Benutzerdefiniert'; IT: 'Personalizzato';
     ES: 'Personalizado'; PT: 'Personalizado'; AF: 'Pasgemaak'),
    (EN: 'New'; PL: 'Nowy'; CS: 'Nová';
     FR: 'Nouvelle'; DE: 'Neu'; IT: 'Nuovo';
     ES: 'Nuevo'; PT: 'Nova'; AF: 'Nuut'),
    (EN: 'Previous'; PL: 'Poprzedni'; CS: 'Předchozí';
     FR: 'Précédente'; DE: 'Vorherige'; IT: 'Precedente';
     ES: 'Anterior'; PT: 'Anterior'; AF: 'Vorige'),
    (EN: 'Recent:'; PL: 'Ostatnio użyte:'; CS: 'Naposledy použité:';
     FR: 'Récentes :'; DE: 'Zuletzt verwendet:'; IT: 'Usati di recente:';
     ES: 'Recientes:'; PT: 'Recentes:'; AF: 'Onlangs gebruik:'),
    (EN: 'Click anywhere to pick a colour. Esc — cancel.'; PL: 'Kliknij w dowolnym miejscu, aby pobrać kolor. Esc — anuluj.'; CS: 'Klepněte kamkoli a vyberte barvu. Esc – zrušit.';
     FR: 'Cliquez n’importe où pour prélever une couleur. Échap – annuler.'; DE: 'Irgendwo klicken, um eine Farbe aufzunehmen. Esc – abbrechen.'; IT: 'Fai clic in un punto qualsiasi per prelevare un colore. Esc – annulla.';
     ES: 'Haz clic en cualquier lugar para tomar un color. Esc – cancelar.'; PT: 'Clique em qualquer lugar para recolher uma cor. Esc – cancelar.'; AF: 'Klik enige plek om ''n kleur te kies. Esc – kanselleer.'),
    (EN: 'Noise reduction...'; PL: 'Redukcja szumu...'; CS: 'Redukce šumu...';
     FR: 'Réduction du bruit...'; DE: 'Rauschreduzierung...'; IT: 'Riduzione del rumore...';
     ES: 'Reducción de ruido...'; PT: 'Redução de ruído...'; AF: 'Geraasvermindering...'),
    (EN: 'Noise reduction — night photos and old phone photos'; PL: 'Redukcja szumu — zdjęcia nocne i stare zdjęcia z telefonu'; CS: 'Redukce šumu – noční snímky a staré fotky z telefonu';
     FR: 'Réduction du bruit – photos de nuit et anciennes photos de téléphone'; DE: 'Rauschreduzierung – Nachtaufnahmen und alte Handyfotos'; IT: 'Riduzione del rumore – foto notturne e vecchie foto da telefono';
     ES: 'Reducción de ruido – fotos nocturnas y fotos antiguas de móvil'; PT: 'Redução de ruído – fotografias noturnas e fotografias antigas de telemóvel'; AF: 'Geraasvermindering – nagfoto''s en ou fonfoto''s'),
    (EN: 'Noise reduction'; PL: 'Redukcja szumu'; CS: 'Redukce šumu';
     FR: 'Réduction du bruit'; DE: 'Rauschreduzierung'; IT: 'Riduzione del rumore';
     ES: 'Reducción de ruido'; PT: 'Redução de ruído'; AF: 'Geraasvermindering'),
    (EN: 'Night photo'; PL: 'Zdjęcie nocne'; CS: 'Noční snímek';
     FR: 'Photo de nuit'; DE: 'Nachtaufnahme'; IT: 'Foto notturna';
     ES: 'Foto nocturna'; PT: 'Fotografia noturna'; AF: 'Nagfoto'),
    (EN: 'Old phone photo'; PL: 'Stare zdjęcie z telefonu'; CS: 'Stará fotka z telefonu';
     FR: 'Ancienne photo de téléphone'; DE: 'Altes Handyfoto'; IT: 'Vecchia foto da telefono';
     ES: 'Foto antigua de móvil'; PT: 'Fotografia antiga de telemóvel'; AF: 'Ou fonfoto'),
    (EN: 'Luminance noise (0-100):'; PL: 'Szum jasności (0–100):'; CS: 'Jasový šum (0-100):';
     FR: 'Bruit de luminance (0-100) :'; DE: 'Helligkeitsrauschen (0-100):'; IT: 'Rumore di luminanza (0-100):';
     ES: 'Ruido de luminancia (0-100):'; PT: 'Ruído de luminância (0-100):'; AF: 'Helderheidsgeraas (0-100):'),
    (EN: 'Colour noise (0-100):'; PL: 'Szum kolorów (0–100):'; CS: 'Barevný šum (0-100):';
     FR: 'Bruit chromatique (0-100) :'; DE: 'Farbrauschen (0-100):'; IT: 'Rumore cromatico (0-100):';
     ES: 'Ruido de color (0-100):'; PT: 'Ruído de cor (0-100):'; AF: 'Kleurgeraas (0-100):'),
    (EN: 'Detail (0-100):'; PL: 'Szczegóły (0–100):'; CS: 'Detaily (0-100):';
     FR: 'Détails (0-100) :'; DE: 'Details (0-100):'; IT: 'Dettagli (0-100):';
     ES: 'Detalle (0-100):'; PT: 'Detalhe (0-100):'; AF: 'Detail (0-100):'),
    (EN: 'JPEG blocks (0-100):'; PL: 'Bloki JPEG (0–100):'; CS: 'Bloky JPEG (0-100):';
     FR: 'Blocs JPEG (0-100) :'; DE: 'JPEG-Blöcke (0-100):'; IT: 'Blocchi JPEG (0-100):';
     ES: 'Bloques JPEG (0-100):'; PT: 'Blocos JPEG (0-100):'; AF: 'JPEG-blokke (0-100):'),
    (EN: 'Remove hot pixels'; PL: 'Usuń gorące piksele'; CS: 'Odstranit horké pixely';
     FR: 'Supprimer les pixels chauds'; DE: 'Hotpixel entfernen'; IT: 'Rimuovi pixel caldi';
     ES: 'Eliminar píxeles calientes'; PT: 'Remover píxeis quentes'; AF: 'Verwyder warm piksels'),
    (EN: 'Keep original image sizes'; PL: 'Zachowaj pierwotne rozmiary obrazów'; CS: 'Zachovat původní velikosti obrázků';
     FR: 'Conserver la taille d’origine des images'; DE: 'Ursprüngliche Bildgrößen beibehalten'; IT: 'Mantieni le dimensioni originali delle immagini';
     ES: 'Mantener los tamaños originales de las imágenes'; PT: 'Manter os tamanhos originais das imagens'; AF: 'Behou oorspronklike beeldgroottes'),
    (EN: 'Larger image: at most %d px high'; PL: 'Większy obraz: najwyżej %d px wysokości'; CS: 'Větší obrázek: nejvýše %d px na výšku';
     FR: 'Image la plus grande : %d px de haut au maximum'; DE: 'Größeres Bild: höchstens %d px hoch'; IT: 'Immagine più grande: al massimo %d px di altezza';
     ES: 'Imagen mayor: como máximo %d px de alto'; PT: 'Imagem maior: no máximo %d px de altura'; AF: 'Groter beeld: hoogstens %d px hoog'),
    (EN: 'Larger image: at most %d px wide'; PL: 'Większy obraz: najwyżej %d px szerokości'; CS: 'Větší obrázek: nejvýše %d px na šířku';
     FR: 'Image la plus grande : %d px de large au maximum'; DE: 'Größeres Bild: höchstens %d px breit'; IT: 'Immagine più grande: al massimo %d px di larghezza';
     ES: 'Imagen mayor: como máximo %d px de ancho'; PT: 'Imagem maior: no máximo %d px de largura'; AF: 'Groter beeld: hoogstens %d px breed'),
    (EN: 'Custom colours:'; PL: 'Kolory niestandardowe:'; CS: 'Vlastní barvy:';
     FR: 'Couleurs personnalisées :'; DE: 'Benutzerdefinierte Farben:'; IT: 'Colori personalizzati:';
     ES: 'Colores personalizados:'; PT: 'Cores personalizadas:'; AF: 'Pasgemaakte kleure:'),
    (EN: 'Add to custom colours'; PL: 'Dodaj do kolorów niestandardowych'; CS: 'Přidat do vlastních barev';
     FR: 'Ajouter aux couleurs personnalisées'; DE: 'Zu benutzerdefinierten Farben hinzufügen'; IT: 'Aggiungi ai colori personalizzati';
     ES: 'Agregar a los colores personalizados'; PT: 'Adicionar às cores personalizadas'; AF: 'Voeg by pasgemaakte kleure'),
    (EN: 'Ink separation:'; PL: 'Podział na farby:'; CS: 'Rozdělení na barvy:';
     FR: 'Séparation des encres :'; DE: 'Farbtrennung:'; IT: 'Separazione degli inchiostri:';
     ES: 'Separación de tintas:'; PT: 'Separação de tintas:'; AF: 'Inkskeiding:'),
    (EN: 'By brightness'; PL: 'Według jasności'; CS: 'Podle jasu';
     FR: 'Par luminosité'; DE: 'Nach Helligkeit'; IT: 'Per luminosità';
     ES: 'Por brillo'; PT: 'Por brilho'; AF: 'Volgens helderheid'),
    (EN: 'By hue'; PL: 'Według barwy'; CS: 'Podle odstínu';
     FR: 'Par teinte'; DE: 'Nach Farbton'; IT: 'Per tonalità';
     ES: 'Por tono'; PT: 'Por matiz'; AF: 'Volgens kleurtoon'),
    (EN: 'Ink palette — the image made only of the chosen inks'; PL: 'Paleta farb — obraz tylko z wybranych farb'; CS: 'Paleta tiskových barev — obraz jen z vybraných barev';
     FR: 'Palette d’encres — l’image faite uniquement des encres choisies'; DE: 'Druckfarbenpalette — das Bild nur aus den gewählten Druckfarben'; IT: 'Tavolozza di inchiostri — l’immagine fatta solo degli inchiostri scelti';
     ES: 'Paleta de tintas — la imagen hecha solo con las tintas elegidas'; PT: 'Paleta de tintas — a imagem feita apenas com as tintas escolhidas'; AF: 'Inkpalet — die beeld slegs uit die gekose ink'),
    (EN: 'Operator''s choice'; PL: 'Według doboru operatora'; CS: 'Podle volby operátora';
     FR: 'Au choix de l’opérateur'; DE: 'Nach Wahl des Druckers'; IT: 'A scelta dell’operatore';
     ES: 'A elección del operador'; PT: 'À escolha do operador'; AF: 'Volgens operateur se keuse'),
    (EN: 'Path'; PL: 'Ścieżka'; CS: 'Cesta';
     FR: 'Chemin'; DE: 'Pfad'; IT: 'Percorso';
     ES: 'Ruta'; PT: 'Caminho'; AF: 'Pad'),
    (EN: 'Erase selection'; PL: 'Wymaż zaznaczenie'; CS: 'Vymazat výběr';
     FR: 'Effacer la sélection'; DE: 'Auswahl löschen'; IT: 'Cancella selezione';
     ES: 'Borrar selección'; PT: 'Apagar seleção'; AF: 'Vee seleksie uit'),
    (EN: 'Drive %s is not available. Connect it and try again.'; PL: 'Dysk %s jest niedostępny. Podłącz go i spróbuj ponownie.'; CS: 'Disk %s není dostupný. Připojte jej a zkuste to znovu.';
     FR: 'Le lecteur %s n’est pas disponible. Connectez-le et réessayez.'; DE: 'Laufwerk %s ist nicht verfügbar. Schließen Sie es an und versuchen Sie es erneut.'; IT: 'L''unità %s non è disponibile. Collegarla e riprovare.';
     ES: 'La unidad %s no está disponible. Conéctela e inténtelo de nuevo.'; PT: 'A unidade %s não está disponível. Ligue-a e tente novamente.'; AF: 'Skyf %s is nie beskikbaar nie. Koppel dit en probeer weer.'),
    (EN: 'Remove it from the recent files list?'; PL: 'Usunąć go z listy ostatnio otwieranych?'; CS: 'Odebrat jej ze seznamu naposledy otevřených?';
     FR: 'Le retirer de la liste des fichiers récents ?'; DE: 'Aus der Liste der zuletzt geöffneten Dateien entfernen?'; IT: 'Rimuoverlo dall''elenco dei file recenti?';
     ES: '¿Quitarlo de la lista de archivos recientes?'; PT: 'Remover da lista de ficheiros recentes?'; AF: 'Verwyder dit uit die lys van onlangse lêers?'),
    (EN: 'Zoomed-out view smoothed or with visible raster texture'; PL: 'Wygładzony albo z widoczną fakturą rastra pomniejszony widok'; CS: 'Oddálený náhled vyhlazený, nebo s viditelnou texturou rastru';
     FR: 'Vue réduite lissée ou avec la texture de trame visible'; DE: 'Verkleinerte Ansicht geglättet oder mit sichtbarer Rasterstruktur'; IT: 'Vista ridotta levigata o con la trama del retino visibile';
     ES: 'Vista reducida suavizada o con la textura de la trama visible'; PT: 'Vista reduzida suavizada ou com a textura da retícula visível'; AF: 'Verkleinde aansig gladgemaak of met sigbare rastertekstuur'),
    (EN: 'Glow — bright areas of the image radiate light'; PL: 'Blask — świecenie jasnych partii obrazu'; CS: 'Záře — světlé části obrázku vyzařují světlo';
     FR: 'Lueur — les zones claires de l’image rayonnent'; DE: 'Glühen — helle Bildbereiche strahlen Licht aus'; IT: 'Bagliore — le zone chiare dell''immagine irradiano luce';
     ES: 'Resplandor — las zonas claras de la imagen irradian luz'; PT: 'Brilho difuso — as zonas claras da imagem irradiam luz'; AF: 'Gloed — ligte dele van die beeld straal lig uit'),
    (EN: 'Raster CMYK — four-colour printing screens'; PL: 'Raster CMYK — rozbarwienie na cztery rastry drukarskie'; CS: 'Rastr CMYK — rozklad na čtyři tiskové rastry';
     FR: 'Trame CMJN — séparation en quatre trames d’impression'; DE: 'CMYK-Raster — Zerlegung in vier Druckraster'; IT: 'Retino CMYK — scomposizione in quattro retini di stampa';
     ES: 'Trama CMYK — separación en cuatro tramas de impresión'; PT: 'Retícula CMYK — separação em quatro retículas de impressão'; AF: 'CMYK-raster — verdeling in vier drukrasters'),
    (EN: 'T-shirt design — image split into ink areas for screen printing'; PL: 'Tworzenie nadruku — podział obrazu na plamy farb do sitodruku'; CS: 'Návrh trička — obraz rozdělený na barevné plochy pro sítotisk';
     FR: 'Conception du t-shirt — image divisée en aplats d’encre pour la sérigraphie'; DE: 'T-Shirt-Design — Bild in Farbflächen für den Siebdruck aufgeteilt'; IT: 'Design per magliette — immagine divisa in aree d''inchiostro per la serigrafia';
     ES: 'Diseño de camiseta — imagen dividida en zonas de tinta para serigrafía'; PT: 'Design da t-shirt — imagem dividida em áreas de tinta para serigrafia'; AF: 'T-hempontwerp — beeld in inkvlakke vir sifdruk verdeel'),
    (EN: 'Selection and protection mask panel (Z)'; PL: 'Panel Zaznaczenie i maska ochronna (Z)'; CS: 'Panel Výběr a ochranná maska (Z)';
     FR: 'Panneau Sélection et masque de protection (Z)'; DE: 'Bereich Auswahl und Schutzmaske (Z)'; IT: 'Pannello Selezione e maschera di protezione (Z)';
     ES: 'Panel Selección y máscara de protección (Z)'; PT: 'Painel Seleção e máscara de proteção (Z)'; AF: 'Paneel Seleksie en beskermingsmasker (Z)'),
    (EN: 'Retouch panel — brushes and tools (R)'; PL: 'Panel Retusz — pędzle i narzędzia (R)'; CS: 'Panel Retuš — štětce a nástroje (R)';
     FR: 'Panneau Retouche — pinceaux et outils (R)'; DE: 'Bereich Retusche — Pinsel und Werkzeuge (R)'; IT: 'Pannello Ritocco — pennelli e strumenti (R)';
     ES: 'Panel Retoque — pinceles y herramientas (R)'; PT: 'Painel Retoque — pincéis e ferramentas (R)'; AF: 'Paneel Retouchering — kwaste en gereedskap (R)'),
    (EN: 'Video or slideshow from a folder of photos'; PL: 'Film albo pokaz z folderu zdjęć'; CS: 'Video nebo prezentace ze složky fotografií';
     FR: 'Vidéo ou diaporama à partir d’un dossier de photos'; DE: 'Video oder Diashow aus einem Fotoordner'; IT: 'Video o presentazione da una cartella di foto';
     ES: 'Vídeo o presentación a partir de una carpeta de fotos'; PT: 'Vídeo ou apresentação a partir de uma pasta de fotografias'; AF: 'Video of skyfievertoning uit ''n gids foto''s'),
    (EN: 'Mosaic of dice, with the number of dice needed'; PL: 'Mozaika z kostek do gry z liczbą potrzebnych kostek'; CS: 'Mozaika z hracích kostek s počtem potřebných kostek';
     FR: 'Mosaïque de dés, avec le nombre de dés nécessaires'; DE: 'Mosaik aus Spielwürfeln mit der Anzahl benötigter Würfel'; IT: 'Mosaico di dadi da gioco, con il numero di dadi necessari';
     ES: 'Mosaico de dados, con el número de dados necesarios'; PT: 'Mosaico de dados, com o número de dados necessários'; AF: 'Mosaïek van dobbelstene, met die aantal benodigde dobbelstene'),
    (EN: 'Autostereogram from image brightness'; PL: 'Autostereogram z jasności obrazu'; CS: 'Autostereogram z jasu obrázku';
     FR: 'Autostéréogramme à partir de la luminosité de l’image'; DE: 'Autostereogramm aus der Bildhelligkeit'; IT: 'Autostereogramma dalla luminosità dell''immagine';
     ES: 'Autoestereograma a partir del brillo de la imagen'; PT: 'Autoestereograma a partir da luminosidade da imagem'; AF: 'Outostereogram uit die beeldhelderheid'),
    (EN: 'Remove a background of similar colour from a corner'; PL: 'Usuwa tło podobnego koloru od narożnika'; CS: 'Odstranit pozadí podobné barvy od rohu';
     FR: 'Supprimer un arrière-plan de couleur similaire à partir d’un coin'; DE: 'Hintergrund ähnlicher Farbe von einer Ecke aus entfernen'; IT: 'Rimuovi uno sfondo di colore simile a partire da un angolo';
     ES: 'Eliminar un fondo de color similar desde una esquina'; PT: 'Remover um fundo de cor semelhante a partir de um canto'; AF: 'Verwyder ''n agtergrond van soortgelyke kleur vanaf ''n hoek'),
    (EN: 'Remove red eye in the selected pupil'; PL: 'Usuwa czerwone oczy w zaznaczonej źrenicy'; CS: 'Odstranit červené oči ve vybrané zornici';
     FR: 'Supprimer les yeux rouges dans la pupille sélectionnée'; DE: 'Rote Augen in der ausgewählten Pupille entfernen'; IT: 'Rimuovi gli occhi rossi nella pupilla selezionata';
     ES: 'Eliminar los ojos rojos en la pupila seleccionada'; PT: 'Remover olhos vermelhos na pupila selecionada'; AF: 'Verwyder rooi oë in die gekose pupil'),
    (EN: 'Sign the photo with text or a logo'; PL: 'Podpisuje zdjęcie tekstem albo logo'; CS: 'Podepsat fotografii textem nebo logem';
     FR: 'Signer la photo avec un texte ou un logo'; DE: 'Foto mit Text oder Logo signieren'; IT: 'Firma la foto con un testo o un logo';
     ES: 'Firmar la foto con un texto o un logotipo'; PT: 'Assinar a fotografia com texto ou logótipo'; AF: 'Onderteken die foto met teks of ''n logo'),
    (EN: 'Two files side by side in one image'; PL: 'Dwa pliki obok siebie na jednym obrazie'; CS: 'Dva soubory vedle sebe v jednom obrázku';
     FR: 'Deux fichiers côte à côte dans une seule image'; DE: 'Zwei Dateien nebeneinander in einem Bild'; IT: 'Due file affiancati in un''unica immagine';
     ES: 'Dos archivos uno al lado del otro en una imagen'; PT: 'Dois ficheiros lado a lado numa imagem'; AF: 'Twee lêers langs mekaar in een beeld'),
    (EN: 'Image as a Workbench background in Amiga resolution'; PL: 'Obraz jako tło Workbench w rozdzielczości Amigi'; CS: 'Obrázek jako pozadí Workbench v rozlišení Amigy';
     FR: 'Image en arrière-plan Workbench à la résolution Amiga'; DE: 'Bild als Workbench-Hintergrund in Amiga-Auflösung'; IT: 'Immagine come sfondo Workbench alla risoluzione Amiga';
     ES: 'Imagen como fondo de Workbench a resolución Amiga'; PT: 'Imagem como fundo do Workbench na resolução Amiga'; AF: 'Beeld as Workbench-agtergrond in Amiga-resolusie'),
    (EN: 'Colour'; PL: 'Kolor'; CS: 'Barva';
     FR: 'Couleur'; DE: 'Farbe'; IT: 'Colore';
     ES: 'Color'; PT: 'Cor'; AF: 'Kleur'),
    (EN: 'Luminosity'; PL: 'Jasność'; CS: 'Světlost';
     FR: 'Luminosité'; DE: 'Luminanz'; IT: 'Luminosità';
     ES: 'Luminosidad'; PT: 'Luminosidade'; AF: 'Luminositeit'),
    (EN: 'Soft light'; PL: 'Światło łagodne'; CS: 'Měkké světlo';
     FR: 'Lumière tamisée'; DE: 'Weiches Licht'; IT: 'Luce soffusa';
     ES: 'Luz suave'; PT: 'Luz suave'; AF: 'Sagte lig'),
    (EN: 'Selective colour...'; PL: 'Korekcja wybranych barw...'; CS: 'Korekce vybraných barev...';
     FR: 'Correction sélective des couleurs…'; DE: 'Selektive Farbkorrektur...'; IT: 'Correzione colore selettiva...';
     ES: 'Corrección de color selectiva...'; PT: 'Correção seletiva de cores...'; AF: 'Selektiewe kleurkorreksie...'),
    (EN: 'Selective colour'; PL: 'Korekcja wybranych barw'; CS: 'Korekce vybraných barev';
     FR: 'Correction sélective des couleurs'; DE: 'Selektive Farbkorrektur'; IT: 'Correzione colore selettiva';
     ES: 'Corrección de color selectiva'; PT: 'Correção seletiva de cores'; AF: 'Selektiewe kleurkorreksie'),
    (EN: 'Change hue, saturation and lightness of one colour range'; PL: 'Zmienia odcień, nasycenie i jasność jednego zakresu barw'; CS: 'Změnit odstín, sytost a světlost jednoho rozsahu barev';
     FR: 'Modifier la teinte, la saturation et la luminosité d’une plage de couleurs'; DE: 'Farbton, Sättigung und Luminanz eines Farbbereichs ändern'; IT: 'Modifica tonalità, saturazione e luminanza di una gamma di colori';
     ES: 'Cambiar el tono, la saturación y la luminancia de una gama de colores'; PT: 'Alterar a tonalidade, a saturação e a luminância de uma gama de cores'; AF: 'Verander die tint, versadiging en ligtheid van een kleurreeks'),
    (EN: 'Colour range:'; PL: 'Zakres barw:'; CS: 'Rozsah barev:';
     FR: 'Plage de couleurs :'; DE: 'Farbbereich:'; IT: 'Gamma di colori:';
     ES: 'Gama de colores:'; PT: 'Gama de cores:'; AF: 'Kleurreeks:'),
    (EN: 'Reset range'; PL: 'Wyzeruj zakres'; CS: 'Vynulovat rozsah';
     FR: 'Réinitialiser la plage'; DE: 'Bereich zurücksetzen'; IT: 'Azzera gamma';
     ES: 'Restablecer gama'; PT: 'Repor gama'; AF: 'Stel reeks terug'),
    (EN: 'Reds'; PL: 'Czerwienie'; CS: 'Červené';
     FR: 'Rouges'; DE: 'Rottöne'; IT: 'Rossi';
     ES: 'Rojos'; PT: 'Vermelhos'; AF: 'Rooi'),
    (EN: 'Oranges'; PL: 'Pomarańcze'; CS: 'Oranžové';
     FR: 'Orangés'; DE: 'Orangetöne'; IT: 'Arancioni';
     ES: 'Naranjas'; PT: 'Laranjas'; AF: 'Oranje'),
    (EN: 'Yellows'; PL: 'Żółcie'; CS: 'Žluté';
     FR: 'Jaunes'; DE: 'Gelbtöne'; IT: 'Gialli';
     ES: 'Amarillos'; PT: 'Amarelos'; AF: 'Geel'),
    (EN: 'Greens'; PL: 'Zielenie'; CS: 'Zelené';
     FR: 'Verts'; DE: 'Grüntöne'; IT: 'Verdi';
     ES: 'Verdes'; PT: 'Verdes'; AF: 'Groen'),
    (EN: 'Aquas'; PL: 'Turkusy'; CS: 'Akvamarínové';
     FR: 'Turquoises'; DE: 'Aquatöne'; IT: 'Acqua';
     ES: 'Aguamarinas'; PT: 'Águas'; AF: 'Akwa'),
    (EN: 'Blues'; PL: 'Błękity'; CS: 'Modré';
     FR: 'Bleus'; DE: 'Blautöne'; IT: 'Blu';
     ES: 'Azules'; PT: 'Azuis'; AF: 'Blou'),
    (EN: 'Purples'; PL: 'Fiolety'; CS: 'Fialové';
     FR: 'Violets'; DE: 'Lilatöne'; IT: 'Viola';
     ES: 'Morados'; PT: 'Roxos'; AF: 'Pers'),
    (EN: 'Magentas'; PL: 'Purpury'; CS: 'Purpurové';
     FR: 'Magentas'; DE: 'Magentatöne'; IT: 'Magenta';
     ES: 'Magentas'; PT: 'Magentas'; AF: 'Magenta'),
    (EN: 'Hue:'; PL: 'Odcień:'; CS: 'Odstín:';
     FR: 'Teinte :'; DE: 'Farbton:'; IT: 'Tonalità:';
     ES: 'Tono:'; PT: 'Tonalidade:'; AF: 'Tint:'),
    (EN: 'Saturation:'; PL: 'Nasycenie:'; CS: 'Sytost:';
     FR: 'Saturation :'; DE: 'Sättigung:'; IT: 'Saturazione:';
     ES: 'Saturación:'; PT: 'Saturação:'; AF: 'Versadiging:'),
    (EN: 'Lightness:'; PL: 'Jasność:'; CS: 'Světlost:';
     FR: 'Luminosité :'; DE: 'Luminanz:'; IT: 'Luminanza:';
     ES: 'Luminancia:'; PT: 'Luminância:'; AF: 'Ligtheid:'),
    (EN: 'Click the preview to pick the colour range'; PL: 'Kliknij podgląd, aby wybrać zakres barw'; CS: 'Klepněte na náhled pro výběr rozsahu barev';
     FR: 'Cliquez sur l’aperçu pour choisir la plage de couleurs'; DE: 'Klicken Sie auf die Vorschau, um den Farbbereich zu wählen'; IT: 'Fare clic sull''anteprima per scegliere la gamma di colori';
     ES: 'Haga clic en la vista previa para elegir la gama de colores'; PT: 'Clique na pré-visualização para escolher a gama de cores'; AF: 'Klik die voorskou om die kleurreeks te kies'),
    (EN: 'Red — clipped highlights; blue — pure black'; PL: 'Czerwone — przepalenia; niebieskie — czysta czerń'; CS: 'Červená — přepálená světla; modrá — čistá černá';
     FR: 'Rouge — hautes lumières brûlées ; bleu — noir pur'; DE: 'Rot — überstrahlte Lichter; Blau — reines Schwarz'; IT: 'Rosso — luci bruciate; blu — nero puro';
     ES: 'Rojo — luces quemadas; azul — negro puro'; PT: 'Vermelho — luzes estouradas; azul — preto puro'; AF: 'Rooi — oorbeligte hoogtepunte; blou — suiwer swart'),
    (EN: 'This is not a ZX Spectrum screen (expected 6912 bytes).'; PL: 'To nie jest ekran ZX Spectrum (wymagane 6912 B).'; CS: 'Toto není obrazovka ZX Spectrum (očekává se 6912 bajtů).';
     FR: 'Ce n’est pas un écran ZX Spectrum (6912 octets attendus).'; DE: 'Dies ist kein ZX-Spectrum-Bildschirm (6912 Bytes erwartet).'; IT: 'Non è uno schermo ZX Spectrum (sono attesi 6912 byte).';
     ES: 'No es una pantalla ZX Spectrum (se esperan 6912 bytes).'; PT: 'Não é uma tela ZX Spectrum (esperados 6912 bytes).'; AF: 'Dit is nie ''n ZX Spectrum-skerm nie (6912 grepe verwag).'),
    (EN: 'SVG image size'; PL: 'Rozmiar obrazu SVG'; CS: 'Velikost obrázku SVG';
     FR: 'Taille de l’image SVG'; DE: 'Größe des SVG-Bildes'; IT: 'Dimensione dell''immagine SVG';
     ES: 'Tamaño de la imagen SVG'; PT: 'Tamanho da imagem SVG'; AF: 'Grootte van SVG-beeld'),
    (EN: 'White background'; PL: 'Białe tło'; CS: 'Bílé pozadí';
     FR: 'Fond blanc'; DE: 'Weißer Hintergrund'; IT: 'Sfondo bianco';
     ES: 'Fondo blanco'; PT: 'Fundo branco'; AF: 'Wit agtergrond'),
    (EN: 'Transparent background'; PL: 'Przezroczyste tło'; CS: 'Průhledné pozadí';
     FR: 'Fond transparent'; DE: 'Transparenter Hintergrund'; IT: 'Sfondo trasparente';
     ES: 'Fondo transparente'; PT: 'Fundo transparente'; AF: 'Deursigtige agtergrond'),
    (EN: 'Remove thin dark lines'; PL: 'Usuń cienkie ciemne linie'; CS: 'Odstranit tenké tmavé čáry';
     FR: 'Supprimer les fines lignes sombres'; DE: 'Dünne dunkle Linien entfernen'; IT: 'Rimuovi le linee scure sottili';
     ES: 'Quitar las líneas oscuras finas'; PT: 'Remover as linhas escuras finas'; AF: 'Verwyder dun donker lyne'),
    (EN: 'Also remove dark areas'; PL: 'Usuń też ciemne powierzchnie'; CS: 'Odstranit i tmavé plochy';
     FR: 'Supprimer aussi les zones sombres'; DE: 'Auch dunkle Flächen entfernen'; IT: 'Rimuovi anche le aree scure';
     ES: 'Quitar también las zonas oscuras'; PT: 'Remover também as áreas escuras'; AF: 'Verwyder ook donker vlakke'),
    (EN: 'Lines up to thickness (px):'; PL: 'Linie do grubości (px):'; CS: 'Čáry do tloušťky (px):';
     FR: 'Lignes jusqu''à l''épaisseur (px) :'; DE: 'Linien bis zur Stärke (px):'; IT: 'Linee fino allo spessore (px):';
     ES: 'Líneas hasta un grosor de (px):'; PT: 'Linhas até à espessura (px):'; AF: 'Lyne tot dikte (px):'),
    (EN: 'Colour under the cursor (hold)'; PL: 'Kolor pod kursorem (przytrzymaj)'; CS: 'Barva pod kurzorem (podržet)';
     FR: 'Couleur sous le curseur (maintenir)'; DE: 'Farbe unter dem Mauszeiger (gedrückt halten)'; IT: 'Colore sotto il cursore (tenere premuto)';
     ES: 'Color bajo el cursor (mantener pulsada)'; PT: 'Cor sob o cursor (manter premida)'; AF: 'Kleur onder die wyser (hou in)'),
    (EN: 'Invert selection'; PL: 'Odwróć zaznaczenie'; CS: 'Invertovat výběr';
     FR: 'Inverser la sélection'; DE: 'Auswahl umkehren'; IT: 'Inverti selezione';
     ES: 'Invertir selección'; PT: 'Inverter seleção'; AF: 'Keer seleksie om'),
    (EN: 'Pixels'; PL: 'Piksele'; CS: 'Pixely';
     FR: 'Pixels'; DE: 'Pixel'; IT: 'Pixel';
     ES: 'Píxeles'; PT: 'Píxeis'; AF: 'Piksels'),
    (EN: 'Grow'; PL: 'Powiększ'; CS: 'Zvětšit';
     FR: 'Dilater'; DE: 'Erweitern'; IT: 'Espandi';
     ES: 'Ampliar'; PT: 'Expandir'; AF: 'Vergroot'),
    (EN: 'Shrink'; PL: 'Zmniejsz'; CS: 'Zmenšit';
     FR: 'Contracter'; DE: 'Verkleinern'; IT: 'Contrai';
     ES: 'Contraer'; PT: 'Contrair'; AF: 'Verklein'),
    (EN: 'No additional settings'; PL: 'Bez dodatkowych ustawień'; CS: 'Bez dalších nastavení';
     FR: 'Aucun réglage supplémentaire'; DE: 'Keine weiteren Einstellungen'; IT: 'Nessuna impostazione aggiuntiva';
     ES: 'Sin ajustes adicionales'; PT: 'Sem definições adicionais'; AF: 'Geen bykomende instellings nie'),
    (EN: 'Enlarges the selection by the given number of pixels and rounds the corners'; PL: 'Powiększa zaznaczenie o podaną liczbę pikseli i zaokrągla rogi'; CS: 'Zvětší výběr o zadaný počet pixelů a zaoblí rohy';
     FR: 'Agrandit la sélection du nombre de pixels indiqué et arrondit les coins'; DE: 'Erweitert die Auswahl um die angegebene Pixelzahl und rundet die Ecken ab'; IT: 'Ingrandisce la selezione del numero di pixel indicato e arrotonda gli angoli';
     ES: 'Amplía la selección en el número de píxeles indicado y redondea las esquinas'; PT: 'Aumenta a seleção no número de píxeis indicado e arredonda os cantos'; AF: 'Vergroot die seleksie met die aangegewe aantal piksels en rond die hoeke af'),
    (EN: 'Shrinks the selection by the given number of pixels'; PL: 'Zmniejsza zaznaczenie o podaną liczbę pikseli'; CS: 'Zmenší výběr o zadaný počet pixelů';
     FR: 'Réduit la sélection du nombre de pixels indiqué'; DE: 'Verkleinert die Auswahl um die angegebene Pixelzahl'; IT: 'Riduce la selezione del numero di pixel indicato';
     ES: 'Reduce la selección en el número de píxeles indicado'; PT: 'Reduz a seleção no número de píxeis indicado'; AF: 'Verklein die seleksie met die aangegewe aantal piksels'),
    (EN: 'In pixels. Applies to the next effect and to the Del key'; PL: 'W pikselach. Działa przy następnym efekcie i przy klawiszu Del'; CS: 'V pixelech. Platí pro další efekt a pro klávesu Del';
     FR: 'En pixels. Agit sur le prochain effet et sur la touche Suppr'; DE: 'In Pixeln. Gilt für den nächsten Effekt und für die Taste Entf'; IT: 'In pixel. Agisce sul prossimo effetto e sul tasto Canc';
     ES: 'En píxeles. Afecta al siguiente efecto y a la tecla Supr'; PT: 'Em píxeis. Aplica-se ao próximo efeito e à tecla Delete'; AF: 'In piksels. Geld vir die volgende effek en vir die Del-sleutel'),
    (EN: 'Proportions'; PL: 'Proporcje'; CS: 'Poměr stran';
     FR: 'Proportions'; DE: 'Seitenverhältnis'; IT: 'Proporzioni';
     ES: 'Proporciones'; PT: 'Proporções'; AF: 'Verhoudings'),
    (EN: 'Any'; PL: 'Dowolne'; CS: 'Libovolný';
     FR: 'Libres'; DE: 'Beliebig'; IT: 'Libere';
     ES: 'Libres'; PT: 'Livres'; AF: 'Enige'),
    (EN: 'As the photo'; PL: 'Jak zdjęcie'; CS: 'Jako fotografie';
     FR: 'Comme la photo'; DE: 'Wie das Foto'; IT: 'Come la foto';
     ES: 'Como la foto'; PT: 'Como a fotografia'; AF: 'Soos die foto'),
    (EN: 'At the start of the name:'; PL: 'Na początku nazwy:'; CS: 'Na začátku názvu:';
     FR: 'Au début du nom :'; DE: 'Am Anfang des Namens:'; IT: 'All''inizio del nome:';
     ES: 'Al principio del nombre:'; PT: 'No início do nome:'; AF: 'Aan die begin van die naam:'),
    (EN: 'At the end of the name:'; PL: 'Na końcu nazwy:'; CS: 'Na konci názvu:';
     FR: 'À la fin du nom :'; DE: 'Am Ende des Namens:'; IT: 'Alla fine del nome:';
     ES: 'Al final del nombre:'; PT: 'No fim do nome:'; AF: 'Aan die einde van die naam:'),
    (EN: 'Example'; PL: 'Przykład'; CS: 'Příklad';
     FR: 'Exemple'; DE: 'Beispiel'; IT: 'Esempio';
     ES: 'Ejemplo'; PT: 'Exemplo'; AF: 'Voorbeeld'),
    (EN: 'Only copy under the new name (photos are not re-saved)'; PL: 'Tylko kopiuj pod nową nazwą (bez przeliczania zdjęć)'; CS: 'Pouze kopírovat pod novým názvem (fotografie se neukládají znovu)';
     FR: 'Copier seulement sous le nouveau nom (sans réenregistrer les photos)'; DE: 'Nur unter neuem Namen kopieren (Fotos werden nicht neu gespeichert)'; IT: 'Copia solo con il nuovo nome (le foto non vengono salvate di nuovo)';
     ES: 'Solo copiar con el nuevo nombre (las fotos no se vuelven a guardar)'; PT: 'Apenas copiar com o novo nome (as fotografias não são gravadas de novo)'; AF: 'Kopieer slegs onder die nuwe naam (foto''s word nie weer gestoor nie)'),
    (EN: 'A file name cannot contain the characters'; PL: 'Nazwa pliku nie może zawierać znaków'; CS: 'Název souboru nesmí obsahovat znaky';
     FR: 'Un nom de fichier ne peut pas contenir les caractères'; DE: 'Ein Dateiname darf diese Zeichen nicht enthalten'; IT: 'Un nome di file non può contenere i caratteri';
     ES: 'Un nombre de archivo no puede contener los caracteres'; PT: 'Um nome de ficheiro não pode conter os caracteres'; AF: '''n Lêernaam mag nie hierdie karakters bevat nie'),
    (EN: 'To copy within the same folder, enter text for the start or the end of the name.'; PL: 'Aby kopiować w tym samym folderze, wpisz dopisek na początku lub na końcu nazwy.'; CS: 'Chcete-li kopírovat do stejné složky, zadejte text na začátek nebo na konec názvu.';
     FR: 'Pour copier dans le même dossier, saisissez un texte pour le début ou la fin du nom.'; DE: 'Um in denselben Ordner zu kopieren, geben Sie einen Text für den Anfang oder das Ende des Namens ein.'; IT: 'Per copiare nella stessa cartella, inserire un testo per l''inizio o la fine del nome.';
     ES: 'Para copiar en la misma carpeta, escriba un texto para el principio o el final del nombre.'; PT: 'Para copiar na mesma pasta, escreva um texto para o início ou o fim do nome.'; AF: 'Om in dieselfde gids te kopieer, tik teks vir die begin of die einde van die naam.'),
    (EN: 'A new name is the same as an existing photo. Enter a different text.'; PL: 'Nowa nazwa pokrywa się z istniejącym zdjęciem. Wpisz inny dopisek.'; CS: 'Nový název se shoduje s existující fotografií. Zadejte jiný text.';
     FR: 'Un nouveau nom est identique à celui d’une photo existante. Saisissez un autre texte.'; DE: 'Ein neuer Name stimmt mit einem vorhandenen Foto überein. Geben Sie einen anderen Text ein.'; IT: 'Un nuovo nome coincide con una foto esistente. Inserire un testo diverso.';
     ES: 'Un nombre nuevo coincide con una foto existente. Escriba otro texto.'; PT: 'Um novo nome coincide com uma fotografia existente. Escreva outro texto.'; AF: '''n Nuwe naam is dieselfde as ''n bestaande foto. Tik ander teks.'),
    (EN: 'The file could not be saved. The previous version has not been changed.'; PL: 'Nie udało się zapisać pliku. Poprzednia wersja pozostała bez zmian.'; CS: 'Soubor se nepodařilo uložit. Předchozí verze zůstala beze změny.';
     FR: 'Impossible d’enregistrer le fichier. La version précédente n’a pas été modifiée.'; DE: 'Die Datei konnte nicht gespeichert werden. Die vorherige Version wurde nicht verändert.'; IT: 'Impossibile salvare il file. La versione precedente non è stata modificata.';
     ES: 'No se ha podido guardar el archivo. La versión anterior no se ha modificado.'; PT: 'Não foi possível guardar o ficheiro. A versão anterior não foi alterada.'; AF: 'Die lêer kon nie gestoor word nie. Die vorige weergawe is nie verander nie.'),
    (EN: 'Curves...'; PL: 'Krzywe...'; CS: 'Křivky...';
     FR: 'Courbes…'; DE: 'Gradationskurven...'; IT: 'Curve...';
     ES: 'Curvas...'; PT: 'Curvas...'; AF: 'Kurwes...'),
    (EN: 'Curves'; PL: 'Krzywe'; CS: 'Křivky';
     FR: 'Courbes'; DE: 'Gradationskurven'; IT: 'Curve';
     ES: 'Curvas'; PT: 'Curvas'; AF: 'Kurwes'),
    (EN: 'Adjust the tone curve - free control of brightness and colour'; PL: 'Krzywa tonalna — dowolna korekta jasności i kolorów'; CS: 'Upravit tónovou křivku - volná kontrola jasu a barev';
     FR: 'Ajuster la courbe tonale - contrôle libre de la luminosité et des couleurs'; DE: 'Gradationskurve anpassen - freie Kontrolle über Helligkeit und Farbe'; IT: 'Regola la curva tonale - controllo libero di luminosità e colore';
     ES: 'Ajustar la curva tonal: control libre del brillo y el color'; PT: 'Ajustar a curva tonal - controlo livre do brilho e da cor'; AF: 'Pas die toonkurwe aan - vrye beheer oor helderheid en kleur'),
    (EN: 'Input'; PL: 'Wejście'; CS: 'Vstup';
     FR: 'Entrée'; DE: 'Eingabe'; IT: 'Input';
     ES: 'Entrada'; PT: 'Entrada'; AF: 'Invoer'),
    (EN: 'Output'; PL: 'Wyjście'; CS: 'Výstup';
     FR: 'Sortie'; DE: 'Ausgabe'; IT: 'Output';
     ES: 'Salida'; PT: 'Saída'; AF: 'Uitvoer'),
    (EN: 'Greyscale with filters...'; PL: 'Szarość z filtrami...'; CS: 'Odstíny šedi s filtry...';
     FR: 'Niveaux de gris avec filtres…'; DE: 'Graustufen mit Filtern...'; IT: 'Scala di grigi con filtri...';
     ES: 'Escala de grises con filtros...'; PT: 'Escala de cinzentos com filtros...'; AF: 'Grysskaal met filters...'),
    (EN: 'Greyscale with filters'; PL: 'Szarość z filtrami'; CS: 'Odstíny šedi s filtry';
     FR: 'Niveaux de gris avec filtres'; DE: 'Graustufen mit Filtern'; IT: 'Scala di grigi con filtri';
     ES: 'Escala de grises con filtros'; PT: 'Escala de cinzentos com filtros'; AF: 'Grysskaal met filters'),
    (EN: 'Greyscale with adjustable brightness of each colour, like colour filters on a lens'; PL: 'Szarość z regulacją jasności barw — jak filtry barwne na obiektywie'; CS: 'Odstíny šedi s nastavitelným jasem barev - jako barevné filtry na objektivu';
     FR: 'Niveaux de gris avec luminosité réglable par couleur - comme des filtres colorés sur l’objectif'; DE: 'Graustufen mit einstellbarer Helligkeit je Farbe - wie Farbfilter vor dem Objektiv'; IT: 'Scala di grigi con luminosità regolabile per colore - come filtri colorati sull’obiettivo';
     ES: 'Escala de grises con brillo ajustable por color: como filtros de color en el objetivo'; PT: 'Escala de cinzentos com brilho ajustável por cor - como filtros de cor na objetiva'; AF: 'Grysskaal met verstelbare helderheid per kleur - soos kleurfilters op die lens'),
    (EN: 'Filter'; PL: 'Filtr'; CS: 'Filtr';
     FR: 'Filtre'; DE: 'Filter'; IT: 'Filtro';
     ES: 'Filtro'; PT: 'Filtro'; AF: 'Filter'),
    (EN: 'No filter'; PL: 'Bez filtra'; CS: 'Bez filtru';
     FR: 'Sans filtre'; DE: 'Kein Filter'; IT: 'Nessun filtro';
     ES: 'Sin filtro'; PT: 'Sem filtro'; AF: 'Geen filter'),
    (EN: 'Red filter'; PL: 'Filtr czerwony'; CS: 'Červený filtr';
     FR: 'Filtre rouge'; DE: 'Rotfilter'; IT: 'Filtro rosso';
     ES: 'Filtro rojo'; PT: 'Filtro vermelho'; AF: 'Rooi filter'),
    (EN: 'Orange filter'; PL: 'Filtr pomarańczowy'; CS: 'Oranžový filtr';
     FR: 'Filtre orange'; DE: 'Orangefilter'; IT: 'Filtro arancione';
     ES: 'Filtro naranja'; PT: 'Filtro laranja'; AF: 'Oranje filter'),
    (EN: 'Yellow filter'; PL: 'Filtr żółty'; CS: 'Žlutý filtr';
     FR: 'Filtre jaune'; DE: 'Gelbfilter'; IT: 'Filtro giallo';
     ES: 'Filtro amarillo'; PT: 'Filtro amarelo'; AF: 'Geel filter'),
    (EN: 'Green filter'; PL: 'Filtr zielony'; CS: 'Zelený filtr';
     FR: 'Filtre vert'; DE: 'Grünfilter'; IT: 'Filtro verde';
     ES: 'Filtro verde'; PT: 'Filtro verde'; AF: 'Groen filter'),
    (EN: 'Blue filter'; PL: 'Filtr niebieski'; CS: 'Modrý filtr';
     FR: 'Filtre bleu'; DE: 'Blaufilter'; IT: 'Filtro blu';
     ES: 'Filtro azul'; PT: 'Filtro azul'; AF: 'Blou filter'),
    (EN: 'Grid'; PL: 'Siatka'; CS: 'Mřížka';
     FR: 'Grille'; DE: 'Raster'; IT: 'Griglia';
     ES: 'Cuadrícula'; PT: 'Grelha'; AF: 'Rooster'),
    (EN: 'No grid'; PL: 'Bez siatki'; CS: 'Bez mřížky';
     FR: 'Sans grille'; DE: 'Ohne Raster'; IT: 'Senza griglia';
     ES: 'Sin cuadrícula'; PT: 'Sem grelha'; AF: 'Geen rooster'),
    (EN: 'Rule of thirds'; PL: 'Trójpodział'; CS: 'Pravidlo třetin';
     FR: 'Règle des tiers'; DE: 'Drittelregel'; IT: 'Regola dei terzi';
     ES: 'Regla de los tercios'; PT: 'Regra dos terços'; AF: 'Reël van derdes'),
    (EN: 'Golden ratio'; PL: 'Złoty podział'; CS: 'Zlatý řez';
     FR: 'Nombre d’or'; DE: 'Goldener Schnitt'; IT: 'Sezione aurea';
     ES: 'Proporción áurea'; PT: 'Proporção áurea'; AF: 'Goue snede'),
    (EN: 'Diagonals'; PL: 'Przekątne'; CS: 'Úhlopříčky';
     FR: 'Diagonales'; DE: 'Diagonalen'; IT: 'Diagonali';
     ES: 'Diagonales'; PT: 'Diagonais'; AF: 'Hoeklyne'),
    (EN: 'Auto tone'; PL: 'Automatyczne tony'; CS: 'Automatické tóny';
     FR: 'Tons automatiques'; DE: 'Auto-Tonwert'; IT: 'Tono automatico';
     ES: 'Tono automático'; PT: 'Tom automático'; AF: 'Outomatiese tone'),
    (EN: 'Auto contrast'; PL: 'Automatyczny kontrast'; CS: 'Automatický kontrast';
     FR: 'Contraste automatique'; DE: 'Auto-Kontrast'; IT: 'Contrasto automatico';
     ES: 'Contraste automático'; PT: 'Contraste automático'; AF: 'Outomatiese kontras'),
    (EN: 'Auto colour'; PL: 'Automatyczne kolory'; CS: 'Automatické barvy';
     FR: 'Couleurs automatiques'; DE: 'Auto-Farbe'; IT: 'Colore automatico';
     ES: 'Color automático'; PT: 'Cor automática'; AF: 'Outomatiese kleure'),
    (EN: 'Stretch each colour channel from black to white - more contrast, less colour cast'; PL: 'Rozciąga każdy kanał barwy od czerni do bieli — więcej kontrastu, mniej zafarbu'; CS: 'Roztáhne každý barevný kanál od černé po bílou - více kontrastu, méně barevného nádechu';
     FR: 'Étire chaque canal de couleur du noir au blanc - plus de contraste, moins de dominante'; DE: 'Streckt jeden Farbkanal von Schwarz bis Weiß - mehr Kontrast, weniger Farbstich'; IT: 'Estende ogni canale di colore dal nero al bianco - più contrasto, meno dominante';
     ES: 'Estira cada canal de color del negro al blanco: más contraste, menos dominante'; PT: 'Estica cada canal de cor do preto ao branco - mais contraste, menos dominante'; AF: 'Rek elke kleurkanaal van swart tot wit - meer kontras, minder kleurtint'),
    (EN: 'Stretch brightness from black to white, colours unchanged'; PL: 'Rozciąga jasność od czerni do bieli, kolory bez zmian'; CS: 'Roztáhne jas od černé po bílou, barvy beze změny';
     FR: 'Étire la luminosité du noir au blanc, couleurs inchangées'; DE: 'Streckt die Helligkeit von Schwarz bis Weiß, Farben unverändert'; IT: 'Estende la luminosità dal nero al bianco, colori invariati';
     ES: 'Estira el brillo del negro al blanco, colores sin cambios'; PT: 'Estica a luminosidade do preto ao branco, cores inalteradas'; AF: 'Rek die helderheid van swart tot wit, kleure onveranderd'),
    (EN: 'Like auto tone, and also removes the colour cast in the midtones'; PL: 'Jak automatyczne tony, a do tego usuwa zafarb w półtonach'; CS: 'Jako automatické tóny a navíc odstraní barevný nádech ve středních tónech';
     FR: 'Comme les tons automatiques, et supprime en plus la dominante dans les tons moyens'; DE: 'Wie Auto-Tonwert und entfernt zusätzlich den Farbstich in den Mitteltönen'; IT: 'Come il tono automatico, e in più elimina la dominante nei toni medi';
     ES: 'Como el tono automático y además elimina la dominante en los medios tonos'; PT: 'Como o tom automático e, além disso, remove a dominante nos meios-tons'; AF: 'Soos outomatiese tone, en verwyder ook die kleurtint in die middeltone'),
    (EN: 'Rotate and mirror'; PL: 'Obrót i lustro'; CS: 'Otočení a zrcadlení';
     FR: 'Rotation et miroir'; DE: 'Drehen und Spiegeln'; IT: 'Rotazione e specchio';
     ES: 'Girar y reflejar'; PT: 'Rodar e espelhar'; AF: 'Draai en spieël'),
    (EN: 'Automatic correction'; PL: 'Automatyczna korekta'; CS: 'Automatická korekce';
     FR: 'Correction automatique'; DE: 'Automatische Korrektur'; IT: 'Correzione automatica';
     ES: 'Corrección automática'; PT: 'Correção automática'; AF: 'Outomatiese korreksie'),
    (EN: 'Automatic correction...'; PL: 'Automatyczna korekta...'; CS: 'Automatická korekce...';
     FR: 'Correction automatique…'; DE: 'Automatische Korrektur...'; IT: 'Correzione automatica...';
     ES: 'Corrección automática...'; PT: 'Correção automática...'; AF: 'Outomatiese korreksie...'),
    (EN: 'Automatic tone, contrast, colour or brightness correction with preview'; PL: 'Automatyczna korekta tonów, kontrastu, kolorów albo jasności z podglądem'; CS: 'Automatická korekce tónů, kontrastu, barev nebo jasu s náhledem';
     FR: 'Correction automatique des tons, du contraste, des couleurs ou de la luminosité avec aperçu'; DE: 'Automatische Korrektur von Tonwert, Kontrast, Farbe oder Helligkeit mit Vorschau'; IT: 'Correzione automatica di tono, contrasto, colore o luminosità con anteprima';
     ES: 'Corrección automática del tono, el contraste, el color o el brillo con vista previa'; PT: 'Correção automática do tom, do contraste, da cor ou da luminosidade com pré-visualização'; AF: 'Outomatiese korreksie van tone, kontras, kleure of helderheid met voorskou'),
    (EN: 'Frame and passe-partout...'; PL: 'Ramka i passe-partout...'; CS: 'Rámeček a pasparta...';
     FR: 'Cadre et passe-partout…'; DE: 'Rahmen und Passepartout...'; IT: 'Cornice e passe-partout...';
     ES: 'Marco y paspartú...'; PT: 'Moldura e passe-partout...'; AF: 'Raam en passe-partout...'),
    (EN: 'Frame and passe-partout'; PL: 'Ramka i passe-partout'; CS: 'Rámeček a pasparta';
     FR: 'Cadre et passe-partout'; DE: 'Rahmen und Passepartout'; IT: 'Cornice e passe-partout';
     ES: 'Marco y paspartú'; PT: 'Moldura e passe-partout'; AF: 'Raam en passe-partout'),
    (EN: 'Add a margin around the photo - frame and passe-partout'; PL: 'Dodaje margines wokół zdjęcia — ramka i passe-partout'; CS: 'Přidat okraj kolem fotografie - rámeček a pasparta';
     FR: 'Ajouter une marge autour de la photo - cadre et passe-partout'; DE: 'Rand um das Foto hinzufügen - Rahmen und Passepartout'; IT: 'Aggiungi un margine attorno alla foto - cornice e passe-partout';
     ES: 'Añadir un margen alrededor de la foto: marco y paspartú'; PT: 'Adicionar uma margem à volta da fotografia - moldura e passe-partout'; AF: 'Voeg ''n rand om die foto by - raam en passe-partout'),
    (EN: 'Margin'; PL: 'Margines'; CS: 'Okraj';
     FR: 'Marge'; DE: 'Rand'; IT: 'Margine';
     ES: 'Margen'; PT: 'Margem'; AF: 'Rand'),
    (EN: 'Extra at the bottom'; PL: 'Dodatkowo u dołu'; CS: 'Navíc dole';
     FR: 'En plus en bas'; DE: 'Zusätzlich unten'; IT: 'In più in basso';
     ES: 'Extra abajo'; PT: 'Extra em baixo'; AF: 'Ekstra onder'),
    (EN: 'New size'; PL: 'Nowy rozmiar'; CS: 'Nová velikost';
     FR: 'Nouvelle taille'; DE: 'Neue Größe'; IT: 'Nuova dimensione';
     ES: 'Nuevo tamaño'; PT: 'Novo tamanho'; AF: 'Nuwe grootte'),
    (EN: 'Colour balance...'; PL: 'Balans kolorów...'; CS: 'Vyvážení barev...';
     FR: 'Balance des couleurs…'; DE: 'Farbbalance...'; IT: 'Bilanciamento colore...';
     ES: 'Equilibrio de color...'; PT: 'Equilíbrio de cor...'; AF: 'Kleurbalans...'),
    (EN: 'Colour balance'; PL: 'Balans kolorów'; CS: 'Vyvážení barev';
     FR: 'Balance des couleurs'; DE: 'Farbbalance'; IT: 'Bilanciamento colore';
     ES: 'Equilibrio de color'; PT: 'Equilíbrio de cor'; AF: 'Kleurbalans'),
    (EN: 'Shift the colour of shadows, midtones and highlights separately'; PL: 'Przesuwa barwę cieni, półtonów i świateł osobno'; CS: 'Posunout barvu stínů, středních tónů a světel zvlášť';
     FR: 'Décaler séparément la couleur des ombres, des tons moyens et des hautes lumières'; DE: 'Farbe von Tiefen, Mitteltönen und Lichtern getrennt verschieben'; IT: 'Sposta separatamente il colore di ombre, toni medi e luci';
     ES: 'Desplazar por separado el color de sombras, medios tonos e iluminaciones'; PT: 'Deslocar separadamente a cor das sombras, meios-tons e realces'; AF: 'Skuif die kleur van skaduwees, middeltone en hoogligte afsonderlik'),
    (EN: 'Shadows'; PL: 'Cienie'; CS: 'Stíny';
     FR: 'Ombres'; DE: 'Tiefen'; IT: 'Ombre';
     ES: 'Sombras'; PT: 'Sombras'; AF: 'Skaduwees'),
    (EN: 'Midtones'; PL: 'Półtony'; CS: 'Střední tóny';
     FR: 'Tons moyens'; DE: 'Mitteltöne'; IT: 'Toni medi';
     ES: 'Medios tonos'; PT: 'Meios-tons'; AF: 'Middeltone'),
    (EN: 'Highlights'; PL: 'Światła'; CS: 'Světla';
     FR: 'Hautes lumières'; DE: 'Lichter'; IT: 'Luci';
     ES: 'Iluminaciones'; PT: 'Realces'; AF: 'Hoogligte'),
    (EN: 'Preserve brightness'; PL: 'Zachowaj jasność'; CS: 'Zachovat jas';
     FR: 'Préserver la luminosité'; DE: 'Helligkeit erhalten'; IT: 'Mantieni luminosità';
     ES: 'Conservar luminosidad'; PT: 'Preservar luminosidade'; AF: 'Behou helderheid'),
    (EN: 'Photo description'; PL: 'Opis zdjęcia'; CS: 'Popis fotografie';
     FR: 'Description de la photo'; DE: 'Bildbeschreibung'; IT: 'Descrizione della foto';
     ES: 'Descripción de la foto'; PT: 'Descrição da fotografia'; AF: 'Fotobeskrywing'),
    (EN: 'Title'; PL: 'Tytuł'; CS: 'Název';
     FR: 'Titre'; DE: 'Titel'; IT: 'Titolo';
     ES: 'Título'; PT: 'Título'; AF: 'Titel'),
    (EN: 'Description'; PL: 'Opis'; CS: 'Popis';
     FR: 'Description'; DE: 'Beschreibung'; IT: 'Descrizione';
     ES: 'Descripción'; PT: 'Descrição'; AF: 'Beskrywing'),
    (EN: 'Keywords'; PL: 'Słowa kluczowe'; CS: 'Klíčová slova';
     FR: 'Mots-clés'; DE: 'Stichwörter'; IT: 'Parole chiave';
     ES: 'Palabras clave'; PT: 'Palavras-chave'; AF: 'Sleutelwoorde'),
    (EN: 'Author'; PL: 'Autor'; CS: 'Autor';
     FR: 'Auteur'; DE: 'Autor'; IT: 'Autore';
     ES: 'Autor'; PT: 'Autor'; AF: 'Outeur'),
    (EN: 'Copyright'; PL: 'Prawa autorskie'; CS: 'Autorská práva';
     FR: 'Droits d’auteur'; DE: 'Urheberrecht'; IT: 'Copyright';
     ES: 'Derechos de autor'; PT: 'Direitos de autor'; AF: 'Kopiereg'),
    (EN: 'Rating'; PL: 'Ocena'; CS: 'Hodnocení';
     FR: 'Note'; DE: 'Bewertung'; IT: 'Valutazione';
     ES: 'Valoración'; PT: 'Classificação'; AF: 'Gradering'),
    (EN: 'Location'; PL: 'Miejsce'; CS: 'Místo';
     FR: 'Lieu'; DE: 'Ort'; IT: 'Luogo';
     ES: 'Ubicación'; PT: 'Local'; AF: 'Ligging'),
    (EN: 'CMYK export for print...'; PL: 'Eksport CMYK do druku...'; CS: 'Export CMYK pro tisk...';
     FR: 'Export CMJN pour l’impression…'; DE: 'CMYK-Export für den Druck...'; IT: 'Esportazione CMYK per la stampa...';
     ES: 'Exportación CMYK para impresión...'; PT: 'Exportação CMYK para impressão...'; AF: 'CMYK-uitvoer vir druk...'),
    (EN: 'CMYK export for print'; PL: 'Eksport CMYK do druku'; CS: 'Export CMYK pro tisk';
     FR: 'Export CMJN pour l’impression'; DE: 'CMYK-Export für den Druck'; IT: 'Esportazione CMYK per la stampa';
     ES: 'Exportación CMYK para impresión'; PT: 'Exportação CMYK para impressão'; AF: 'CMYK-uitvoer vir druk'),
    (EN: 'The image will be converted to CMYK with the selected printing profile (ICC) and saved as TIFF or JPEG with the profile embedded. The image in the program does not change.'; PL: 'Obraz zostanie przeliczony do CMYK wybranym profilem druku (ICC) i zapisany jako TIFF albo JPEG z osadzonym profilem. Obraz w programie się nie zmienia.'; CS: 'Obrázek bude převeden do CMYK vybraným tiskovým profilem (ICC) a uložen jako TIFF nebo JPEG s vloženým profilem. Obrázek v programu se nezmění.';
     FR: 'L’image sera convertie en CMJN avec le profil d’impression choisi (ICC) et enregistrée en TIFF ou JPEG avec le profil incorporé. L’image dans le programme n’est pas modifiée.'; DE: 'Das Bild wird mit dem gewählten Druckprofil (ICC) in CMYK umgerechnet und als TIFF oder JPEG mit eingebettetem Profil gespeichert. Das Bild im Programm wird nicht verändert.'; IT: 'L’immagine verrà convertita in CMYK con il profilo di stampa scelto (ICC) e salvata come TIFF o JPEG con il profilo incorporato. L’immagine nel programma non viene modificata.';
     ES: 'La imagen se convertirá a CMYK con el perfil de impresión elegido (ICC) y se guardará como TIFF o JPEG con el perfil incrustado. La imagen en el programa no cambia.'; PT: 'A imagem será convertida para CMYK com o perfil de impressão escolhido (ICC) e guardada como TIFF ou JPEG com o perfil incorporado. A imagem no programa não é alterada.'; AF: 'Die beeld word met die gekose drukprofiel (ICC) na CMYK omgeskakel en as TIFF of JPEG met die ingebedde profiel gestoor. Die beeld in die program word nie verander nie.'),
    (EN: 'Size on disk'; PL: 'Rozmiar na dysku'; CS: 'Velikost na disku';
     FR: 'Taille sur le disque'; DE: 'Größe auf dem Datenträger'; IT: 'Dimensione su disco';
     ES: 'Tamaño en disco'; PT: 'Tamanho no disco'; AF: 'Grootte op skyf'),
    (EN: 'Compression'; PL: 'Kompresja'; CS: 'Komprese';
     FR: 'Compression'; DE: 'Komprimierung'; IT: 'Compressione';
     ES: 'Compresión'; PT: 'Compressão'; AF: 'Kompressie'),
    (EN: 'lossy'; PL: 'stratna'; CS: 'ztrátová';
     FR: 'avec perte'; DE: 'verlustbehaftet'; IT: 'con perdita';
     ES: 'con pérdida'; PT: 'com perdas'; AF: 'met verlies'),
    (EN: 'lossless'; PL: 'bezstratna'; CS: 'bezeztrátová';
     FR: 'sans perte'; DE: 'verlustfrei'; IT: 'senza perdita';
     ES: 'sin pérdida'; PT: 'sem perdas'; AF: 'verliesloos'),
    (EN: 'progressive'; PL: 'progresywna'; CS: 'progresivní';
     FR: 'progressive'; DE: 'progressiv'; IT: 'progressiva';
     ES: 'progresiva'; PT: 'progressiva'; AF: 'progressief'),
    (EN: 'Dimensions'; PL: 'Wymiary'; CS: 'Rozměry';
     FR: 'Dimensions'; DE: 'Abmessungen'; IT: 'Dimensioni';
     ES: 'Dimensiones'; PT: 'Dimensões'; AF: 'Afmetings'),
    (EN: 'Resolution'; PL: 'Rozdzielczość'; CS: 'Rozlišení';
     FR: 'Résolution'; DE: 'Auflösung'; IT: 'Risoluzione';
     ES: 'Resolución'; PT: 'Resolução'; AF: 'Resolusie'),
    (EN: 'Print size'; PL: 'Wymiary w druku'; CS: 'Tisková velikost';
     FR: 'Taille d’impression'; DE: 'Druckgröße'; IT: 'Dimensioni di stampa';
     ES: 'Tamaño de impresión'; PT: 'Tamanho de impressão'; AF: 'Drukgrootte'),
    (EN: 'Size in memory'; PL: 'Rozmiar w pamięci'; CS: 'Velikost v paměti';
     FR: 'Taille en mémoire'; DE: 'Größe im Arbeitsspeicher'; IT: 'Dimensione in memoria';
     ES: 'Tamaño en memoria'; PT: 'Tamanho na memória'; AF: 'Grootte in geheue'),
    (EN: 'Colour mode'; PL: 'Tryb kolorów'; CS: 'Barevný režim';
     FR: 'Mode colorimétrique'; DE: 'Farbmodus'; IT: 'Modalità colore';
     ES: 'Modo de color'; PT: 'Modo de cor'; AF: 'Kleurmodus'),
    (EN: 'Bit depth'; PL: 'Głębia bitowa'; CS: 'Bitová hloubka';
     FR: 'Profondeur de bits'; DE: 'Bittiefe'; IT: 'Profondità di bit';
     ES: 'Profundidad de bits'; PT: 'Profundidade de bits'; AF: 'Bisdiepte'),
    (EN: 'Colour profile (ICC)'; PL: 'Profil kolorów (ICC)'; CS: 'Barevný profil (ICC)';
     FR: 'Profil colorimétrique (ICC)'; DE: 'Farbprofil (ICC)'; IT: 'Profilo colore (ICC)';
     ES: 'Perfil de color (ICC)'; PT: 'Perfil de cor (ICC)'; AF: 'Kleurprofiel (ICC)'),
    (EN: 'SVG (black and white)'; PL: 'SVG (czarno-biały)'; CS: 'SVG (černobílý)';
     FR: 'SVG (noir et blanc)'; DE: 'SVG (schwarz-weiß)'; IT: 'SVG (bianco e nero)';
     ES: 'SVG (blanco y negro)'; PT: 'SVG (preto e branco)'; AF: 'SVG (swart-wit)'),
    (EN: 'SVG saving works only for black-and-white images. Use Linocut or Threshold first.'; PL: 'Zapis SVG działa tylko dla obrazów czarno-białych. Najpierw użyj Linorytu albo Progu.'; CS: 'Ukládání SVG funguje jen pro černobílé obrázky. Nejprve použijte Linoryt nebo Práh.';
     FR: 'L’enregistrement SVG ne fonctionne que pour les images en noir et blanc. Utilisez d’abord Linogravure ou Seuil.'; DE: 'Das Speichern als SVG funktioniert nur bei Schwarz-Weiß-Bildern. Verwenden Sie zuerst Linolschnitt oder Schwellwert.'; IT: 'Il salvataggio SVG funziona solo per immagini in bianco e nero. Applicare prima Linoleografia o Soglia.';
     ES: 'El guardado SVG solo funciona con imágenes en blanco y negro. Aplique primero Linograbado o Umbral.'; PT: 'A gravação SVG só funciona com imagens a preto e branco. Aplique primeiro Linogravura ou Limiar.'; AF: 'SVG-stoor werk slegs vir swart-wit beelde. Gebruik eers Linosnee of Drempel.'),
    (EN: 'The image has too many small dots (halftone, dithering or noise after Threshold). The SVG file would be too large for vector programs. Use Linocut first.'; PL: 'Obraz ma zbyt wiele drobnych punktów (raster, roztrząsanie albo szum po Progu). Plik SVG byłby za duży dla programów wektorowych. Najpierw użyj Linorytu.'; CS: 'Obrázek obsahuje příliš mnoho drobných bodů (rastr, rozptylování nebo šum po Prahu). Soubor SVG by byl pro vektorové programy příliš velký. Nejprve použijte Linoryt.';
     FR: 'L’image contient trop de petits points (trame, tramage ou bruit après Seuil). Le fichier SVG serait trop volumineux pour les logiciels vectoriels. Utilisez d’abord Linogravure.'; DE: 'Das Bild enthält zu viele kleine Punkte (Raster, Dithering oder Rauschen nach Schwellwert). Die SVG-Datei wäre für Vektorprogramme zu groß. Verwenden Sie zuerst Linolschnitt.'; IT: 'L''immagine contiene troppi piccoli punti (retino, dithering o rumore dopo Soglia). Il file SVG sarebbe troppo grande per i programmi vettoriali. Applicare prima Linoleografia.';
     ES: 'La imagen tiene demasiados puntos pequeños (trama, tramado o ruido tras Umbral). El archivo SVG sería demasiado grande para los programas vectoriales. Aplique primero Linograbado.'; PT: 'A imagem tem demasiados pontos pequenos (retícula, pontilhado ou ruído após Limiar). O ficheiro SVG seria demasiado grande para os programas vetoriais. Aplique primeiro Linogravura.'; AF: 'Die beeld het te veel klein kolletjies (raster, ditering of geraas ná Drempel). Die SVG-lêer sou te groot wees vir vektorprogramme. Gebruik eers Linosnee.'),
    (EN: 'Raster graphics editor for Windows'; PL: 'Edytor grafik rastrowych dla Windows'; CS: 'Editor rastrové grafiky pro Windows';
     FR: 'Éditeur d’images matricielles pour Windows'; DE: 'Rastergrafik-Editor für Windows'; IT: 'Editor di grafica raster per Windows';
     ES: 'Editor de gráficos rasterizados para Windows'; PT: 'Editor de gráficos raster para Windows'; AF: 'Rastergrafiese redigeerder vir Windows'),
    (EN: 'Written in Delphi (Object Pascal/VCL) as native code'; PL: 'Napisany w Delphi (Object Pascal/VCL) jako kod natywny'; CS: 'Napsán v Delphi (Object Pascal/VCL) jako nativní kód';
     FR: 'Écrit en Delphi (Object Pascal/VCL) en code natif'; DE: 'In Delphi (Object Pascal/VCL) als nativer Code geschrieben'; IT: 'Scritto in Delphi (Object Pascal/VCL) come codice nativo';
     ES: 'Escrito en Delphi (Object Pascal/VCL) como código nativo'; PT: 'Escrito em Delphi (Object Pascal/VCL) como código nativo'; AF: 'Geskryf in Delphi (Object Pascal/VCL) as inheemse kode'),
    (EN: 'Requires no .NET, Java or any additional installation'; PL: 'Nie wymaga .NET, Javy ani żadnych dodatkowych instalacji'; CS: 'Nevyžaduje .NET, Javu ani žádné další instalace';
     FR: 'Ne nécessite ni .NET, ni Java, ni aucune installation supplémentaire'; DE: 'Benötigt weder .NET noch Java oder sonstige Installationen'; IT: 'Non richiede .NET, Java né altre installazioni';
     ES: 'No requiere .NET, Java ni ninguna instalación adicional'; PT: 'Não requer .NET, Java nem qualquer instalação adicional'; AF: 'Benodig nie .NET, Java of enige bykomende installasies nie'),
    (EN: 'No layers — sliders and live preview of effects'; PL: 'Praca bez warstw — suwaki i podgląd efektów na żywo'; CS: 'Práce bez vrstev — posuvníky a živý náhled efektů';
     FR: 'Travail sans calques — curseurs et aperçu des effets en direct'; DE: 'Arbeit ohne Ebenen — Schieberegler und Live-Vorschau der Effekte'; IT: 'Lavoro senza livelli — cursori e anteprima degli effetti in tempo reale';
     ES: 'Trabajo sin capas — controles deslizantes y vista previa de efectos en tiempo real'; PT: 'Trabalho sem camadas — controlos deslizantes e pré-visualização dos efeitos em tempo real'; AF: 'Werk sonder lae — skuifbalke en lewendige voorskou van effekte'),
    (EN: 'SVG file support: Skia library'; PL: 'Obsługa plików SVG: biblioteka Skia'; CS: 'Podpora souborů SVG: knihovna Skia';
     FR: 'Prise en charge des fichiers SVG : bibliothèque Skia'; DE: 'SVG-Unterstützung: Skia-Bibliothek'; IT: 'Supporto dei file SVG: libreria Skia';
     ES: 'Compatibilidad con archivos SVG: biblioteca Skia'; PT: 'Suporte de ficheiros SVG: biblioteca Skia'; AF: 'SVG-lêerondersteuning: Skia-biblioteek'),
    (EN: 'Shadows and highlights...'; PL: 'Cienie i światła...'; CS: 'Stíny a světla...';
     FR: 'Ombres et hautes lumières…'; DE: 'Tiefen und Lichter...'; IT: 'Ombre e luci...';
     ES: 'Sombras e iluminaciones...'; PT: 'Sombras e realces...'; AF: 'Skaduwees en hoogligte...'),
    (EN: 'Shadows and highlights'; PL: 'Cienie i światła'; CS: 'Stíny a světla';
     FR: 'Ombres et hautes lumières'; DE: 'Tiefen und Lichter'; IT: 'Ombre e luci';
     ES: 'Sombras e iluminaciones'; PT: 'Sombras e realces'; AF: 'Skaduwees en hoogligte'),
    (EN: 'Lighten or darken highlights, midtones and shadows separately'; PL: 'Osobne rozjaśnianie lub przyciemnianie świateł, półtonów i cieni'; CS: 'Odděleně zesvětlit nebo ztmavit světla, střední tóny a stíny';
     FR: 'Éclaircir ou assombrir séparément les hautes lumières, les tons moyens et les ombres'; DE: 'Lichter, Mitteltöne und Tiefen getrennt aufhellen oder abdunkeln'; IT: 'Schiarisci o scurisci separatamente luci, toni medi e ombre';
     ES: 'Aclarar u oscurecer por separado las iluminaciones, los medios tonos y las sombras'; PT: 'Clarear ou escurecer separadamente os realces, os meios-tons e as sombras'; AF: 'Verhelder of verdonker hoogligte, middeltone en skaduwees afsonderlik'),
    (EN: 'Histogram scale'; PL: 'Skala histogramu'; CS: 'Měřítko histogramu';
     FR: 'Échelle de l’histogramme'; DE: 'Histogrammskalierung'; IT: 'Scala dell''istogramma';
     ES: 'Escala del histograma'; PT: 'Escala do histograma'; AF: 'Histogramskaal'),
    (EN: 'Chromatic aberration correction...'; PL: 'Korekta aberracji chromatycznej...'; CS: 'Korekce chromatické aberace...';
     FR: 'Correction de l’aberration chromatique…'; DE: 'Korrektur der chromatischen Aberration...'; IT: 'Correzione dell''aberrazione cromatica...';
     ES: 'Corrección de la aberración cromática...'; PT: 'Correção da aberração cromática...'; AF: 'Korreksie van chromatiese aberrasie...'),
    (EN: 'Chromatic aberration correction'; PL: 'Korekta aberracji chromatycznej'; CS: 'Korekce chromatické aberace';
     FR: 'Correction de l’aberration chromatique'; DE: 'Korrektur der chromatischen Aberration'; IT: 'Correzione dell''aberrazione cromatica';
     ES: 'Corrección de la aberración cromática'; PT: 'Correção da aberração cromática'; AF: 'Korreksie van chromatiese aberrasie'),
    (EN: 'Removes coloured fringes on the edges of objects'; PL: 'Usuwa kolorowe obwódki na krawędziach przedmiotów'; CS: 'Odstraní barevné lemy na okrajích předmětů';
     FR: 'Supprime les franges colorées sur les bords des objets'; DE: 'Entfernt farbige Säume an den Kanten von Objekten'; IT: 'Rimuove i bordi colorati sui contorni degli oggetti';
     ES: 'Elimina los halos de color en los bordes de los objetos'; PT: 'Remove as franjas coloridas nos contornos dos objetos'; AF: 'Verwyder gekleurde rande aan die kante van voorwerpe'),
    (EN: 'Colour from samples'; PL: 'Kolor z gotowych próbek'; CS: 'Barva ze vzorků';
     FR: 'Couleur des échantillons'; DE: 'Farbe aus Mustern'; IT: 'Colore dai campioni';
     ES: 'Color de las muestras'; PT: 'Cor das amostras'; AF: 'Kleur uit monsters'),
    (EN: 'Colour picked from the preview'; PL: 'Kolor pobrany z podglądu'; CS: 'Barva odebraná z náhledu';
     FR: 'Couleur prélevée dans l’aperçu'; DE: 'Farbe aus der Vorschau'; IT: 'Colore prelevato dall''anteprima';
     ES: 'Color tomado de la vista previa'; PT: 'Cor recolhida da pré-visualização'; AF: 'Kleur uit die voorskou geneem'),
    (EN: 'Level'; PL: 'Poziom'; CS: 'Úroveň';
     FR: 'Niveau'; DE: 'Stufe'; IT: 'Livello';
     ES: 'Nivel'; PT: 'Nível'; AF: 'Vlak'),
    (EN: 'View at 5% scale'; PL: 'Podgląd w skali 5%'; CS: 'Zobrazit v měřítku 5%';
     FR: 'Afficher l’image à l’échelle 5 %'; DE: 'Bild im Maßstab 5% anzeigen'; IT: 'Visualizza al 5%';
     ES: 'Ver al 5%'; PT: 'Visualizar a 5%'; AF: 'Wys teen 5%-skaal'),
    (EN: 'View at 10% scale'; PL: 'Podgląd w skali 10%'; CS: 'Zobrazit v měřítku 10%';
     FR: 'Afficher l’image à l’échelle 10 %'; DE: 'Bild im Maßstab 10% anzeigen'; IT: 'Visualizza al 10%';
     ES: 'Ver al 10%'; PT: 'Visualizar a 10%'; AF: 'Wys teen 10%-skaal'),
    (EN: 'View at 800% scale'; PL: 'Podgląd w skali 800%'; CS: 'Zobrazit v měřítku 800%';
     FR: 'Afficher l’image à l’échelle 800 %'; DE: 'Bild im Maßstab 800% anzeigen'; IT: 'Visualizza all''800%';
     ES: 'Ver al 800%'; PT: 'Visualizar a 800%'; AF: 'Wys teen 800%-skaal'),
    (EN: 'View at 1600% scale'; PL: 'Podgląd w skali 1600%'; CS: 'Zobrazit v měřítku 1600%';
     FR: 'Afficher l’image à l’échelle 1600 %'; DE: 'Bild im Maßstab 1600% anzeigen'; IT: 'Visualizza al 1600%';
     ES: 'Ver al 1600%'; PT: 'Visualizar a 1600%'; AF: 'Wys teen 1600%-skaal'),
    (EN: 'Show selection'; PL: 'Pokaż zaznaczenie'; CS: 'Zobrazit výběr';
     FR: 'Afficher la sélection'; DE: 'Auswahl anzeigen'; IT: 'Mostra selezione';
     ES: 'Mostrar selección'; PT: 'Mostrar seleção'; AF: 'Wys seleksie'),
    (EN: 'The program over the whole screen, without the title bar'; PL: 'Program na całym ekranie, bez paska tytułu'; CS: 'Program na celé obrazovce, bez záhlaví okna';
     FR: 'Le programme sur tout l’écran, sans barre de titre'; DE: 'Das Programm auf dem ganzen Bildschirm, ohne Titelleiste'; IT: 'Il programma su tutto lo schermo, senza barra del titolo';
     ES: 'El programa en toda la pantalla, sin barra de título'; PT: 'O programa em todo o ecrã, sem barra de título'; AF: 'Die program op die hele skerm, sonder titelbalk'),
    (EN: 'Show or hide the selection outline'; PL: 'Pokazuje lub chowa kontur zaznaczenia'; CS: 'Zobrazí nebo skryje obrys výběru';
     FR: 'Affiche ou masque le contour de la sélection'; DE: 'Blendet den Umriss der Auswahl ein oder aus'; IT: 'Mostra o nasconde il contorno della selezione';
     ES: 'Muestra u oculta el contorno de la selección'; PT: 'Mostra ou oculta o contorno da seleção'; AF: 'Wys of versteek die omlyning van die seleksie'),
    (EN: 'Show or hide the protection mask hatching'; PL: 'Pokazuje lub chowa kreskowanie maski ochronnej'; CS: 'Zobrazí nebo skryje šrafování ochranné masky';
     FR: 'Affiche ou masque les hachures du masque de protection'; DE: 'Blendet die Schraffur der Schutzmaske ein oder aus'; IT: 'Mostra o nasconde il tratteggio della maschera di protezione';
     ES: 'Muestra u oculta el rayado de la máscara de protección'; PT: 'Mostra ou oculta o tracejado da máscara de proteção'; AF: 'Wys of versteek die arsering van die beskermingsmasker'),
    (EN: 'Change DPI...'; PL: 'Zmiana DPI...'; CS: 'Změnit DPI...';
     FR: 'Modifier les DPI…'; DE: 'DPI ändern...'; IT: 'Cambia DPI...';
     ES: 'Cambiar DPI...'; PT: 'Alterar DPI...'; AF: 'Verander DPI...'),
    (EN: 'Change DPI'; PL: 'Zmiana DPI'; CS: 'Změnit DPI';
     FR: 'Modifier les DPI'; DE: 'DPI ändern'; IT: 'Cambia DPI';
     ES: 'Cambiar DPI'; PT: 'Alterar DPI'; AF: 'Verander DPI'),
    (EN: 'Changing DPI does not resample pixels; it only changes the print size.'; PL: 'Zmiana DPI nie przelicza pikseli, zmienia tylko wymiary w druku.'; CS: 'Změna DPI nepřepočítává pixely, mění jen tiskovou velikost.';
     FR: 'La modification des DPI ne rééchantillonne pas les pixels ; seule la taille d’impression change.'; DE: 'Das Ändern der DPI rechnet die Pixel nicht um, nur die Druckgröße ändert sich.'; IT: 'La modifica dei DPI non ricampiona i pixel, cambia solo la dimensione di stampa.';
     ES: 'Cambiar los DPI no remuestrea los píxeles, solo cambia el tamaño de impresión.'; PT: 'Alterar os DPI não reamostra os píxeis, apenas muda o tamanho de impressão.'; AF: 'Om die DPI te verander, herbereken nie die piksels nie; net die drukgrootte verander.'),
    (EN: 'Sampling:'; PL: 'Próbkowanie:'; CS: 'Vzorkování:';
     FR: 'Échantillonnage :'; DE: 'Abtastung:'; IT: 'Campionamento:';
     ES: 'Muestreo:'; PT: 'Amostragem:'; AF: 'Monsterneming:'),
    (EN: 'No smoothing (nearest neighbour)'; PL: 'Bez wygładzania (najbliższy sąsiad)'; CS: 'Bez vyhlazení (nejbližší soused)';
     FR: 'Sans lissage (plus proche voisin)'; DE: 'Ohne Glättung (nächster Nachbar)'; IT: 'Senza smussatura (vicino più prossimo)';
     ES: 'Sin suavizado (vecino más próximo)'; PT: 'Sem suavização (vizinho mais próximo)'; AF: 'Sonder gladmaak (naaste buurman)'),
    (EN: 'Bilinear'; PL: 'Dwuliniowe (Bilinear)'; CS: 'Bilineární';
     FR: 'Bilinéaire'; DE: 'Bilinear'; IT: 'Bilineare';
     ES: 'Bilineal'; PT: 'Bilinear'; AF: 'Bilineêr'),
    (EN: 'Bicubic'; PL: 'Dwusześcienne (Bicubic)'; CS: 'Bikubické';
     FR: 'Bicubique'; DE: 'Bikubisch'; IT: 'Bicubica';
     ES: 'Bicúbica'; PT: 'Bicúbica'; AF: 'Bikubies'),
    (EN: 'Rendering intent:'; PL: 'Metoda przeliczania kolorów:'; CS: 'Metoda převodu barev:';
     FR: 'Mode de rendu :'; DE: 'Renderpriorität:'; IT: 'Intento di rendering:';
     ES: 'Propósito de interpretación:'; PT: 'Intenção de renderização:'; AF: 'Kleuromskakelingsmetode:'),
    (EN: 'Perceptual'; PL: 'Percepcyjna'; CS: 'Perceptuální';
     FR: 'Perceptif'; DE: 'Perzeptiv'; IT: 'Percettivo';
     ES: 'Perceptual'; PT: 'Percetual'; AF: 'Perseptueel'),
    (EN: 'Relative colorimetric (default)'; PL: 'Względna kolorymetryczna (domyślna)'; CS: 'Relativní kolorimetrická (výchozí)';
     FR: 'Colorimétrie relative (par défaut)'; DE: 'Relativ farbmetrisch (Standard)'; IT: 'Colorimetrico relativo (predefinito)';
     ES: 'Colorimétrico relativo (predeterminado)'; PT: 'Colorimétrica relativa (predefinição)'; AF: 'Relatief kolorimetries (verstek)'),
    (EN: 'Absolute colorimetric'; PL: 'Absolutna kolorymetryczna'; CS: 'Absolutní kolorimetrická';
     FR: 'Colorimétrie absolue'; DE: 'Absolut farbmetrisch'; IT: 'Colorimetrico assoluto';
     ES: 'Colorimétrico absoluto'; PT: 'Colorimétrica absoluta'; AF: 'Absoluut kolorimetries'),
    (EN: 'Black point compensation'; PL: 'Kompensacja punktu czerni'; CS: 'Kompenzace černého bodu';
     FR: 'Compensation du point noir'; DE: 'Schwarzpunktkompensation'; IT: 'Compensazione del punto nero';
     ES: 'Compensación del punto negro'; PT: 'Compensação do ponto preto'; AF: 'Swartpuntkompensasie'),
    (EN: 'Colour management: LittleCMS library (MIT licence)'; PL: 'Zarządzanie kolorem: biblioteka LittleCMS (licencja MIT)'; CS: 'Správa barev: knihovna LittleCMS (licence MIT)';
     FR: 'Gestion des couleurs : bibliothèque LittleCMS (licence MIT)'; DE: 'Farbmanagement: LittleCMS-Bibliothek (MIT-Lizenz)'; IT: 'Gestione del colore: libreria LittleCMS (licenza MIT)';
     ES: 'Gestión del color: biblioteca LittleCMS (licencia MIT)'; PT: 'Gestão de cor: biblioteca LittleCMS (licença MIT)'; AF: 'Kleurbestuur: LittleCMS-biblioteek (MIT-lisensie)'),
    (EN: 'The lcms2.dll file is missing from the program folder.'; PL: 'Brak pliku lcms2.dll w katalogu programu.'; CS: 'Ve složce programu chybí soubor lcms2.dll.';
     FR: 'Le fichier lcms2.dll est absent du dossier du programme.'; DE: 'Die Datei lcms2.dll fehlt im Programmordner.'; IT: 'Il file lcms2.dll manca nella cartella del programma.';
     ES: 'Falta el archivo lcms2.dll en la carpeta del programa.'; PT: 'Falta o ficheiro lcms2.dll na pasta do programa.'; AF: 'Die lêer lcms2.dll ontbreek in die programgids.'),
    (EN: 'Saturation (graphics)'; PL: 'Nasycenie'; CS: 'Sytost';
     FR: 'Saturation'; DE: 'Sättigung'; IT: 'Saturazione';
     ES: 'Saturación'; PT: 'Saturação'; AF: 'Versadiging'),
    (EN: 'Format details'; PL: 'Szczegóły formatu'; CS: 'Podrobnosti formátu';
     FR: 'Détails du format'; DE: 'Formatdetails'; IT: 'Dettagli del formato';
     ES: 'Detalles del formato'; PT: 'Detalhes do formato'; AF: 'Formaatbesonderhede'),
    (EN: 'Software'; PL: 'Program'; CS: 'Program';
     FR: 'Logiciel'; DE: 'Software'; IT: 'Software';
     ES: 'Software'; PT: 'Programa'; AF: 'Sagteware'),
    (EN: 'Comment'; PL: 'Komentarz'; CS: 'Komentář';
     FR: 'Commentaire'; DE: 'Kommentar'; IT: 'Commento';
     ES: 'Comentario'; PT: 'Comentário'; AF: 'Kommentaar'),
    (EN: 'Date saved'; PL: 'Data zapisu'; CS: 'Datum uložení';
     FR: 'Date d’enregistrement'; DE: 'Speicherdatum'; IT: 'Data di salvataggio';
     ES: 'Fecha de guardado'; PT: 'Data de gravação'; AF: 'Datum gestoor'),
    (EN: 'Date created'; PL: 'Data utworzenia'; CS: 'Datum vytvoření';
     FR: 'Date de création'; DE: 'Erstellungsdatum'; IT: 'Data di creazione';
     ES: 'Fecha de creación'; PT: 'Data de criação'; AF: 'Datum geskep'),
    (EN: 'Interlacing'; PL: 'Przeplot'; CS: 'Prokládání';
     FR: 'Entrelacement'; DE: 'Zeilensprung'; IT: 'Interlacciamento';
     ES: 'Entrelazado'; PT: 'Entrelaçamento'; AF: 'Vervlegting'),
    (EN: 'Source'; PL: 'Źródło'; CS: 'Zdroj';
     FR: 'Source'; DE: 'Quelle'; IT: 'Origine';
     ES: 'Origen'; PT: 'Origem'; AF: 'Bron'),
    (EN: 'Frames'; PL: 'Klatki'; CS: 'Snímky';
     FR: 'Images'; DE: 'Einzelbilder'; IT: 'Fotogrammi';
     ES: 'Fotogramas'; PT: 'Fotogramas'; AF: 'Rame'),
    (EN: 'Loops'; PL: 'Powtórzenia'; CS: 'Opakování';
     FR: 'Répétitions'; DE: 'Wiederholungen'; IT: 'Ripetizioni';
     ES: 'Repeticiones'; PT: 'Repetições'; AF: 'Herhalings'),
    (EN: 'Infinite'; PL: 'Bez końca'; CS: 'Nekonečně';
     FR: 'Sans fin'; DE: 'Endlos'; IT: 'Senza fine';
     ES: 'Sin fin'; PT: 'Sem fim'; AF: 'Eindeloos'),
    (EN: 'Duration'; PL: 'Czas trwania'; CS: 'Doba trvání';
     FR: 'Durée'; DE: 'Dauer'; IT: 'Durata';
     ES: 'Duración'; PT: 'Duração'; AF: 'Duur'),
    (EN: 'Version'; PL: 'Wersja'; CS: 'Verze';
     FR: 'Version'; DE: 'Version'; IT: 'Versione';
     ES: 'Versión'; PT: 'Versão'; AF: 'Weergawe'),
    (EN: 'Transparency'; PL: 'Przezroczystość'; CS: 'Průhlednost';
     FR: 'Transparence'; DE: 'Transparenz'; IT: 'Trasparenza';
     ES: 'Transparencia'; PT: 'Transparência'; AF: 'Deursigtigheid'),
    (EN: 'Pages'; PL: 'Strony'; CS: 'Stránky';
     FR: 'Pages'; DE: 'Seiten'; IT: 'Pagine';
     ES: 'Páginas'; PT: 'Páginas'; AF: 'Bladsye'),
    (EN: 'Document name'; PL: 'Nazwa dokumentu'; CS: 'Název dokumentu';
     FR: 'Nom du document'; DE: 'Dokumentname'; IT: 'Nome del documento';
     ES: 'Nombre del documento'; PT: 'Nome do documento'; AF: 'Dokumentnaam'),
    (EN: 'Page name'; PL: 'Nazwa strony'; CS: 'Název stránky';
     FR: 'Nom de la page'; DE: 'Seitenname'; IT: 'Nome della pagina';
     ES: 'Nombre de la página'; PT: 'Nome da página'; AF: 'Bladsynaam'),
    (EN: 'Computer'; PL: 'Komputer'; CS: 'Počítač';
     FR: 'Ordinateur'; DE: 'Computer'; IT: 'Computer';
     ES: 'Ordenador'; PT: 'Computador'; AF: 'Rekenaar'),
    (EN: 'Image ID'; PL: 'Identyfikator obrazu'; CS: 'Identifikátor obrázku';
     FR: 'Identifiant de l’image'; DE: 'Bildkennung'; IT: 'Identificativo immagine';
     ES: 'Identificador de imagen'; PT: 'Identificador da imagem'; AF: 'Beeld-ID'),
    (EN: 'Job'; PL: 'Zadanie'; CS: 'Úloha';
     FR: 'Tâche'; DE: 'Auftrag'; IT: 'Lavoro';
     ES: 'Trabajo'; PT: 'Trabalho'; AF: 'Taak'),
    (EN: 'Screen mode'; PL: 'Tryb ekranu'; CS: 'Režim obrazovky';
     FR: 'Mode d’écran'; DE: 'Bildschirmmodus'; IT: 'Modalità schermo';
     ES: 'Modo de pantalla'; PT: 'Modo de ecrã'; AF: 'Skermmodus'),
    (EN: 'Bitplanes'; PL: 'Płaszczyzny bitowe'; CS: 'Bitové roviny';
     FR: 'Plans de bits'; DE: 'Bitebenen'; IT: 'Piani di bit';
     ES: 'Planos de bits'; PT: 'Planos de bits'; AF: 'Bitvlakke'),
    (EN: 'Pixel aspect ratio'; PL: 'Proporcje piksela'; CS: 'Poměr stran pixelu';
     FR: 'Rapport d’aspect des pixels'; DE: 'Pixel-Seitenverhältnis'; IT: 'Proporzioni dei pixel';
     ES: 'Relación de aspecto del píxel'; PT: 'Proporção do píxel'; AF: 'Pikselaspekverhouding'),
    (EN: 'Colour cycling'; PL: 'Cykle kolorów'; CS: 'Cyklování barev';
     FR: 'Cycles de couleurs'; DE: 'Farbzyklen'; IT: 'Cicli di colore';
     ES: 'Ciclos de color'; PT: 'Ciclos de cor'; AF: 'Kleursiklusse'),
    (EN: 'Colour space'; PL: 'Przestrzeń kolorów'; CS: 'Barevný prostor';
     FR: 'Espace colorimétrique'; DE: 'Farbraum'; IT: 'Spazio colore';
     ES: 'Espacio de color'; PT: 'Espaço de cor'; AF: 'Kleurruimte'),
    (EN: 'Calibrated RGB'; PL: 'Kalibrowane RGB'; CS: 'Kalibrované RGB';
     FR: 'RVB calibré'; DE: 'Kalibriertes RGB'; IT: 'RGB calibrato';
     ES: 'RGB calibrado'; PT: 'RGB calibrado'; AF: 'Gekalibreerde RGB'),
    (EN: 'Linked profile'; PL: 'Profil w osobnym pliku'; CS: 'Profil v samostatném souboru';
     FR: 'Profil dans un fichier séparé'; DE: 'Profil in separater Datei'; IT: 'Profilo in un file separato';
     ES: 'Perfil en un archivo aparte'; PT: 'Perfil num ficheiro separado'; AF: 'Profiel in ''n aparte lêer'),
    (EN: 'Size in file'; PL: 'Wymiary w pliku'; CS: 'Rozměry v souboru';
     FR: 'Dimensions dans le fichier'; DE: 'Abmessungen in der Datei'; IT: 'Dimensioni nel file';
     ES: 'Dimensiones en el archivo'; PT: 'Dimensões no ficheiro'; AF: 'Afmetings in lêer'),
    (EN: 'Assign colour profile...'; PL: 'Przypisanie profilu kolorów...'; CS: 'Přiřadit barevný profil...';
     FR: 'Attribuer un profil colorimétrique…'; DE: 'Farbprofil zuweisen...'; IT: 'Assegna profilo colore...';
     ES: 'Asignar perfil de color...'; PT: 'Atribuir perfil de cor...'; AF: 'Ken kleurprofiel toe...'),
    (EN: 'Assign colour profile'; PL: 'Przypisanie profilu kolorów'; CS: 'Přiřadit barevný profil';
     FR: 'Attribuer un profil colorimétrique'; DE: 'Farbprofil zuweisen'; IT: 'Assegna profilo colore';
     ES: 'Asignar perfil de color'; PT: 'Atribuir perfil de cor'; AF: 'Ken kleurprofiel toe'),
    (EN: 'Image saved in colour space'; PL: 'Obraz zapisano w przestrzeni'; CS: 'Obrázek byl uložen v prostoru';
     FR: 'Image enregistrée dans l’espace colorimétrique'; DE: 'Bild gespeichert im Farbraum'; IT: 'Immagine salvata nello spazio colore';
     ES: 'Imagen guardada en el espacio de color'; PT: 'Imagem guardada no espaço de cor'; AF: 'Beeld gestoor in kleurruimte'),
    (EN: 'From ICC file...'; PL: 'Z pliku ICC...'; CS: 'Ze souboru ICC...';
     FR: 'Depuis un fichier ICC…'; DE: 'Aus ICC-Datei...'; IT: 'Da file ICC...';
     ES: 'Desde archivo ICC...'; PT: 'De ficheiro ICC...'; AF: 'Uit ICC-lêer...'),
    (EN: 'This image has already been converted to sRGB from the profile embedded in the file. Assigning another profile would distort the colours.'; PL: 'Ten obraz został już przeliczony do sRGB z profilu osadzonego w pliku. Ponowne przypisanie profilu zniekształciłoby kolory.'; CS: 'Tento obrázek již byl převeden do sRGB z profilu vloženého v souboru. Přiřazení dalšího profilu by zkreslilo barvy.';
     FR: 'Cette image a déjà été convertie en sRGB à partir du profil intégré au fichier. L’attribution d’un autre profil fausserait les couleurs.'; DE: 'Dieses Bild wurde bereits anhand des in der Datei eingebetteten Profils nach sRGB konvertiert. Das Zuweisen eines weiteren Profils würde die Farben verfälschen.'; IT: 'Questa immagine è già stata convertita in sRGB dal profilo incorporato nel file. L''assegnazione di un altro profilo altererebbe i colori.';
     ES: 'Esta imagen ya se ha convertido a sRGB a partir del perfil incrustado en el archivo. Asignar otro perfil distorsionaría los colores.'; PT: 'Esta imagem já foi convertida para sRGB a partir do perfil incorporado no ficheiro. Atribuir outro perfil distorceria as cores.'; AF: 'Hierdie beeld is reeds vanaf die profiel wat in die lêer ingebed is na sRGB omgeskakel. Om nog ''n profiel toe te ken, sal die kleure verwring.'),
    (EN: 'The selected file is not an RGB colour profile.'; PL: 'Wybrany plik nie jest profilem kolorów RGB.'; CS: 'Vybraný soubor není barevný profil RGB.';
     FR: 'Le fichier sélectionné n’est pas un profil colorimétrique RGB.'; DE: 'Die ausgewählte Datei ist kein RGB-Farbprofil.'; IT: 'Il file selezionato non è un profilo colore RGB.';
     ES: 'El archivo seleccionado no es un perfil de color RGB.'; PT: 'O ficheiro selecionado não é um perfil de cor RGB.'; AF: 'Die gekose lêer is nie ''n RGB-kleurprofiel nie.'),
    (EN: 'Pixel grid'; PL: 'Siatka pikseli'; CS: 'Mřížka pixelů';
     FR: 'Grille des pixels'; DE: 'Pixelraster'; IT: 'Griglia dei pixel';
     ES: 'Cuadrícula de píxeles'; PT: 'Grelha de píxeis'; AF: 'Pikselrooster'),
    (EN: 'Lines between pixels at 800% zoom and above'; PL: 'Linie między pikselami przy powiększeniu od 800%'; CS: 'Čáry mezi pixely při zvětšení od 800%';
     FR: 'Lignes entre les pixels à partir d’un zoom de 800 %'; DE: 'Linien zwischen den Pixeln ab 800% Vergrößerung'; IT: 'Linee tra i pixel da un ingrandimento dell''800%';
     ES: 'Líneas entre los píxeles con un zoom del 800% o más'; PT: 'Linhas entre os píxeis com ampliação a partir de 800%'; AF: 'Lyne tussen piksels by 800%-vergroting en meer'),
    (EN: 'Photo information'; PL: 'Informacje o zdjęciu'; CS: 'Informace o fotografii';
     FR: 'Informations de la photo'; DE: 'Fotoinformationen'; IT: 'Informazioni della foto';
     ES: 'Información de la foto'; PT: 'Informações da fotografia'; AF: 'Foto-inligting'),
    (EN: 'Dithering (smoother tonal transitions)'; PL: 'Roztrząsanie (lepsze przejścia tonalne)'; CS: 'Dithering (plynulejší tónové přechody)';
     FR: 'Tramage (transitions tonales plus douces)'; DE: 'Dithering (weichere Tonübergänge)'; IT: 'Retinatura (transizioni tonali più morbide)';
     ES: 'Difuminado (transiciones tonales más suaves)'; PT: 'Reticulação (transições tonais mais suaves)'; AF: 'Dither (gladder toonoorgange)'),
    (EN: 'Applies to: JPEG, TIFF, WebP, PNG'; PL: 'Dotyczy: JPEG, TIFF, WebP, PNG'; CS: 'Platí pro: JPEG, TIFF, WebP, PNG';
     FR: 'S’applique à : JPEG, TIFF, WebP, PNG'; DE: 'Gilt für: JPEG, TIFF, WebP, PNG'; IT: 'Si applica a: JPEG, TIFF, WebP, PNG';
     ES: 'Se aplica a: JPEG, TIFF, WebP, PNG'; PT: 'Aplica-se a: JPEG, TIFF, WebP, PNG'; AF: 'Geld vir: JPEG, TIFF, WebP, PNG'),
    (EN: 'Previous state (hold)'; PL: 'Poprzedni stan (przytrzymaj)'; CS: 'Předchozí stav (podržet)';
     FR: 'État précédent (maintenir)'; DE: 'Vorheriger Zustand (gedrückt halten)'; IT: 'Stato precedente (tenere premuto)';
     ES: 'Estado anterior (mantener pulsada)'; PT: 'Estado anterior (manter premida)'; AF: 'Vorige toestand (hou in)'),
    (EN: 'Rotate by any angle...'; PL: 'Obrót o dowolny kąt...'; CS: 'Otočit o libovolný úhel...';
     FR: 'Pivoter d’un angle quelconque…'; DE: 'Um beliebigen Winkel drehen...'; IT: 'Ruota di un angolo qualsiasi...';
     ES: 'Girar un ángulo cualquiera...'; PT: 'Rodar por um ângulo qualquer...'; AF: 'Draai deur enige hoek...'),
    (EN: 'Rotate by any angle'; PL: 'Obrót o dowolny kąt'; CS: 'Otočení o libovolný úhel';
     FR: 'Rotation d’un angle quelconque'; DE: 'Drehen um beliebigen Winkel'; IT: 'Rotazione di un angolo qualsiasi';
     ES: 'Giro de un ángulo cualquiera'; PT: 'Rotação por um ângulo qualquer'; AF: 'Draai deur enige hoek'),
    (EN: 'Rotate by any angle; straighten along a line drawn on the preview'; PL: 'Obrót o dowolny kąt; prostowanie według linii narysowanej na podglądzie'; CS: 'Otočení o libovolný úhel; narovnání podle čáry nakreslené v náhledu';
     FR: 'Rotation d’un angle quelconque ; redressement selon une ligne tracée sur l’aperçu'; DE: 'Drehen um beliebigen Winkel; Begradigen entlang einer in der Vorschau gezogenen Linie'; IT: 'Rotazione di un angolo qualsiasi; raddrizzamento lungo una linea tracciata nell''anteprima';
     ES: 'Giro de un ángulo cualquiera; enderezado según una línea trazada en la vista previa'; PT: 'Rotação por um ângulo qualquer; endireitamento segundo uma linha traçada na pré-visualização'; AF: 'Draai deur enige hoek; maak reguit volgens ''n lyn wat op die voorskou getrek is'),
    (EN: 'Crop to rectangle'; PL: 'Przytnij do prostokąta'; CS: 'Oříznout na obdélník';
     FR: 'Rogner en rectangle'; DE: 'Auf Rechteck zuschneiden'; IT: 'Ritaglia a rettangolo';
     ES: 'Recortar a rectángulo'; PT: 'Recortar em retângulo'; AF: 'Snoei tot reghoek'),
    (EN: 'Whole image (transparent corners)'; PL: 'Cały obraz (rogi przezroczyste)'; CS: 'Celý obrázek (průhledné rohy)';
     FR: 'Image entière (coins transparents)'; DE: 'Ganzes Bild (transparente Ecken)'; IT: 'Immagine intera (angoli trasparenti)';
     ES: 'Imagen completa (esquinas transparentes)'; PT: 'Imagem completa (cantos transparentes)'; AF: 'Hele beeld (deursigtige hoeke)'),
    (EN: 'Drag along a line that should be horizontal or vertical'; PL: 'Przeciągnij wzdłuż linii, która ma być pozioma albo pionowa'; CS: 'Táhněte podél čáry, která má být vodorovná nebo svislá';
     FR: 'Faites glisser le long d’une ligne qui doit être horizontale ou verticale'; DE: 'Ziehen Sie entlang einer Linie, die waagerecht oder senkrecht sein soll'; IT: 'Trascina lungo una linea che deve essere orizzontale o verticale';
     ES: 'Arrastre a lo largo de una línea que deba quedar horizontal o vertical'; PT: 'Arraste ao longo de uma linha que deva ficar horizontal ou vertical'; AF: 'Sleep langs ''n lyn wat horisontaal of vertikaal moet wees'),
    (EN: 'Keep one colour...'; PL: 'Jeden kolor...'; CS: 'Ponechat jednu barvu...';
     FR: 'Garder une seule couleur…'; DE: 'Eine Farbe behalten...'; IT: 'Mantieni un solo colore...';
     ES: 'Conservar un solo color...'; PT: 'Manter uma só cor...'; AF: 'Hou een kleur...'),
    (EN: 'Keep one colour'; PL: 'Jeden kolor'; CS: 'Ponechat jednu barvu';
     FR: 'Garder une seule couleur'; DE: 'Eine Farbe behalten'; IT: 'Mantieni un solo colore';
     ES: 'Conservar un solo color'; PT: 'Manter uma só cor'; AF: 'Hou een kleur'),
    (EN: 'Keeps only the clicked colour; the rest of the photo turns grey or sepia'; PL: 'Zostawia tylko kliknięty kolor; reszta zdjęcia przechodzi w szarość albo sepię'; CS: 'Ponechá jen barvu, na kterou klepnete; zbytek fotografie zešedne nebo dostane sépiový tón';
     FR: 'Garde uniquement la couleur cliquée ; le reste de la photo passe en gris ou en sépia'; DE: 'Behält nur die angeklickte Farbe; der Rest des Fotos wird grau oder sepiafarben'; IT: 'Mantiene solo il colore cliccato; il resto della foto diventa grigio o seppia';
     ES: 'Conserva solo el color en el que se hace clic; el resto de la foto pasa a gris o sepia'; PT: 'Mantém apenas a cor clicada; o resto da fotografia passa a cinzento ou sépia'; AF: 'Hou net die kleur waarop geklik is; die res van die foto word grys of sepia'),
    (EN: 'Only the area connected to the clicked spot'; PL: 'Tylko obszar połączony z klikniętym miejscem'; CS: 'Jen oblast spojená s místem klepnutí';
     FR: 'Uniquement la zone reliée à l’endroit cliqué'; DE: 'Nur der mit der angeklickten Stelle verbundene Bereich'; IT: 'Solo l''area collegata al punto cliccato';
     ES: 'Solo la zona conectada con el punto pulsado'; PT: 'Apenas a área ligada ao ponto clicado'; AF: 'Slegs die gebied wat aan die geklikte plek verbind is'),
    (EN: 'Rest of the photo'; PL: 'Reszta zdjęcia'; CS: 'Zbytek fotografie';
     FR: 'Reste de la photo'; DE: 'Rest des Fotos'; IT: 'Resto della foto';
     ES: 'Resto de la foto'; PT: 'Resto da fotografia'; AF: 'Res van die foto'),
    (EN: 'Rest saturation'; PL: 'Nasycenie reszty'; CS: 'Sytost zbytku';
     FR: 'Saturation du reste'; DE: 'Sättigung des Rests'; IT: 'Saturazione del resto';
     ES: 'Saturación del resto'; PT: 'Saturação do resto'; AF: 'Versadiging van die res'),
    (EN: 'Click the colour to keep in the preview'; PL: 'Kliknij w podglądzie kolor, który ma zostać'; CS: 'Klepněte v náhledu na barvu, která má zůstat';
     FR: 'Cliquez dans l’aperçu sur la couleur à conserver'; DE: 'Klicken Sie in der Vorschau auf die Farbe, die bleiben soll'; IT: 'Fai clic nell''anteprima sul colore da mantenere';
     ES: 'Haga clic en la vista previa sobre el color que debe conservarse'; PT: 'Clique na pré-visualização sobre a cor a manter'; AF: 'Klik in die voorskou op die kleur wat moet bly'),
    (EN: 'Star filter...'; PL: 'Filtr gwiazdkowy...'; CS: 'Hvězdicový filtr...';
     FR: 'Filtre étoile…'; DE: 'Sternfilter...'; IT: 'Filtro stella...';
     ES: 'Filtro de estrella...'; PT: 'Filtro de estrela...'; AF: 'Sterfilter...'),
    (EN: 'Star filter'; PL: 'Filtr gwiazdkowy'; CS: 'Hvězdicový filtr';
     FR: 'Filtre étoile'; DE: 'Sternfilter'; IT: 'Filtro stella';
     ES: 'Filtro de estrella'; PT: 'Filtro de estrela'; AF: 'Sterfilter'),
    (EN: 'Rays of light from bright spots such as street lamps, reflections and candles'; PL: 'Promienie światła od jasnych punktów: latarni, odbić, świec'; CS: 'Paprsky světla z jasných bodů, jako jsou lampy, odlesky a svíčky';
     FR: 'Rayons de lumière partant des points lumineux : réverbères, reflets, bougies'; DE: 'Lichtstrahlen von hellen Punkten wie Straßenlaternen, Spiegelungen und Kerzen'; IT: 'Raggi di luce dai punti luminosi come lampioni, riflessi e candele';
     ES: 'Rayos de luz desde puntos brillantes como farolas, reflejos y velas'; PT: 'Raios de luz a partir de pontos brilhantes, como candeeiros, reflexos e velas'; AF: 'Ligstrale uit helder kolle soos straatligte, weerkaatsings en kerse'),
    (EN: 'Number of arms (4-16):'; PL: 'Liczba ramion (4–16):'; CS: 'Počet cípů (4-16):';
     FR: 'Nombre de branches (4-16) :'; DE: 'Anzahl der Zacken (4-16):'; IT: 'Numero di punte (4-16):';
     ES: 'Número de puntas (4-16):'; PT: 'Número de pontas (4-16):'; AF: 'Aantal punte (4-16):'),
    (EN: 'Ray length (1-100):'; PL: 'Długość promieni (1–100):'; CS: 'Délka paprsků (1-100):';
     FR: 'Longueur des rayons (1-100) :'; DE: 'Strahlenlänge (1-100):'; IT: 'Lunghezza dei raggi (1-100):';
     ES: 'Longitud de los rayos (1-100):'; PT: 'Comprimento dos raios (1-100):'; AF: 'Straallengte (1-100):'),
    (EN: 'Brightness threshold (1-100):'; PL: 'Próg jasności (1–100):'; CS: 'Práh jasu (1-100):';
     FR: 'Seuil de luminosité (1-100) :'; DE: 'Helligkeitsschwelle (1-100):'; IT: 'Soglia di luminosità (1-100):';
     ES: 'Umbral de brillo (1-100):'; PT: 'Limiar de brilho (1-100):'; AF: 'Helderheidsdrempel (1-100):'),
    (EN: 'Ray brightness (1-100):'; PL: 'Jasność promieni (1–100):'; CS: 'Jas paprsků (1-100):';
     FR: 'Luminosité des rayons (1-100) :'; DE: 'Strahlenhelligkeit (1-100):'; IT: 'Luminosità dei raggi (1-100):';
     ES: 'Brillo de los rayos (1-100):'; PT: 'Brilho dos raios (1-100):'; AF: 'Straalhelderheid (1-100):'),
    (EN: 'Star rotation (0-90°):'; PL: 'Kąt obrotu gwiazdek (0–90°):'; CS: 'Natočení hvězdiček (0-90°):';
     FR: 'Rotation des étoiles (0-90°) :'; DE: 'Drehung der Sterne (0-90°):'; IT: 'Rotazione delle stelle (0-90°):';
     ES: 'Rotación de las estrellas (0-90°):'; PT: 'Rotação das estrelas (0-90°):'; AF: 'Rotasie van die sterre (0-90°):'),
    (EN: 'Radial blur...'; PL: 'Rozmycie promieniste...'; CS: 'Radiální rozmazání...';
     FR: 'Flou radial…'; DE: 'Radialer Weichzeichner...'; IT: 'Sfocatura radiale...';
     ES: 'Desenfoque radial...'; PT: 'Desfocagem radial...'; AF: 'Radiale vervaging...'),
    (EN: 'Radial blur'; PL: 'Rozmycie promieniste'; CS: 'Radiální rozmazání';
     FR: 'Flou radial'; DE: 'Radialer Weichzeichner'; IT: 'Sfocatura radiale';
     ES: 'Desenfoque radial'; PT: 'Desfocagem radial'; AF: 'Radiale vervaging'),
    (EN: 'Zoom burst or rotation around a point clicked in the preview'; PL: 'Najazd albo obrót wokół punktu klikniętego w podglądzie'; CS: 'Přiblížení nebo otočení kolem bodu, na který klepnete v náhledu';
     FR: 'Zoom ou rotation autour d’un point cliqué dans l’aperçu'; DE: 'Zoom oder Drehung um einen in der Vorschau angeklickten Punkt'; IT: 'Zoom o rotazione attorno a un punto cliccato nell''anteprima';
     ES: 'Zoom o giro alrededor de un punto en el que se hace clic en la vista previa'; PT: 'Zoom ou rotação em torno de um ponto clicado na pré-visualização'; AF: 'Zoem of rotasie om ''n punt waarop in die voorskou geklik is'),
    (EN: 'Blur type'; PL: 'Rodzaj'; CS: 'Typ';
     FR: 'Type'; DE: 'Art'; IT: 'Tipo';
     ES: 'Tipo'; PT: 'Tipo'; AF: 'Soort'),
    (EN: 'Zoom burst'; PL: 'Najazd'; CS: 'Přiblížení';
     FR: 'Zoom'; DE: 'Zoom'; IT: 'Zoom';
     ES: 'Zoom'; PT: 'Zoom'; AF: 'Zoem'),
    (EN: 'Click the preview to set the centre.'; PL: 'Kliknij w podglądzie, żeby ustawić środek.'; CS: 'Klepnutím v náhledu nastavíte střed.';
     FR: 'Cliquez dans l’aperçu pour placer le centre.'; DE: 'Klicken Sie in die Vorschau, um die Mitte festzulegen.'; IT: 'Fai clic nell''anteprima per impostare il centro.';
     ES: 'Haga clic en la vista previa para fijar el centro.'; PT: 'Clique na pré-visualização para definir o centro.'; AF: 'Klik in die voorskou om die middelpunt te stel.'),
    (EN: 'Motion blur...'; PL: 'Rozmycie ruchu...'; CS: 'Rozmazání pohybem...';
     FR: 'Flou de mouvement…'; DE: 'Bewegungsunschärfe...'; IT: 'Sfocatura di movimento...';
     ES: 'Desenfoque de movimiento...'; PT: 'Desfocagem de movimento...'; AF: 'Bewegingsvervaging...'),
    (EN: 'Motion blur'; PL: 'Rozmycie ruchu'; CS: 'Rozmazání pohybem';
     FR: 'Flou de mouvement'; DE: 'Bewegungsunschärfe'; IT: 'Sfocatura di movimento';
     ES: 'Desenfoque de movimiento'; PT: 'Desfocagem de movimento'; AF: 'Bewegingsvervaging'),
    (EN: 'Streaks in one direction, as if the camera or subject were moving'; PL: 'Smugi w jednym kierunku, jak przy poruszeniu aparatu albo obiektu'; CS: 'Šmouhy jedním směrem, jako by se pohnul fotoaparát nebo objekt';
     FR: 'Traînées dans une seule direction, comme si l’appareil ou le sujet bougeait'; DE: 'Schlieren in eine Richtung, als hätten sich Kamera oder Motiv bewegt'; IT: 'Scie in una sola direzione, come se la fotocamera o il soggetto si muovessero';
     ES: 'Estelas en una sola dirección, como si la cámara o el sujeto se movieran'; PT: 'Rastos numa só direção, como se a câmara ou o motivo se movessem'; AF: 'Strepe in een rigting, asof die kamera of onderwerp beweeg het'),
    (EN: 'Angle (0-359°):'; PL: 'Kąt (0–359°):'; CS: 'Úhel (0-359°):';
     FR: 'Angle (0-359°) :'; DE: 'Winkel (0-359°):'; IT: 'Angolo (0-359°):';
     ES: 'Ángulo (0-359°):'; PT: 'Ângulo (0-359°):'; AF: 'Hoek (0-359°):'),
    (EN: 'Length (1-100):'; PL: 'Długość (1–100):'; CS: 'Délka (1-100):';
     FR: 'Longueur (1-100) :'; DE: 'Länge (1-100):'; IT: 'Lunghezza (1-100):';
     ES: 'Longitud (1-100):'; PT: 'Comprimento (1-100):'; AF: 'Lengte (1-100):'),
    (EN: 'Wind...'; PL: 'Wiatr...'; CS: 'Vítr...';
     FR: 'Vent…'; DE: 'Wind...'; IT: 'Vento...';
     ES: 'Viento...'; PT: 'Vento...'; AF: 'Wind...'),
    (EN: 'Wind'; PL: 'Wiatr'; CS: 'Vítr';
     FR: 'Vent'; DE: 'Wind'; IT: 'Vento';
     ES: 'Viento'; PT: 'Vento'; AF: 'Wind'),
    (EN: 'Streaks trailing from objects over the background in one direction'; PL: 'Smugi ciągnące się od przedmiotów po tle w jedną stronę'; CS: 'Šmouhy táhnoucí se od předmětů přes pozadí jedním směrem';
     FR: 'Traînées partant des objets sur le fond dans une seule direction'; DE: 'Schlieren, die sich von Gegenständen über den Hintergrund in eine Richtung ziehen'; IT: 'Scie che partono dagli oggetti sullo sfondo in una sola direzione';
     ES: 'Estelas que parten de los objetos sobre el fondo en una sola dirección'; PT: 'Rastos que partem dos objetos sobre o fundo numa só direção'; AF: 'Strepe wat in een rigting van voorwerpe af oor die agtergrond trek'),
    (EN: 'Streak density (1-100):'; PL: 'Gęstość smug (1–100):'; CS: 'Hustota šmouh (1-100):';
     FR: 'Densité des traînées (1-100) :'; DE: 'Schlierendichte (1-100):'; IT: 'Densità delle scie (1-100):';
     ES: 'Densidad de las estelas (1-100):'; PT: 'Densidade dos rastos (1-100):'; AF: 'Streepdigtheid (1-100):'),
    (EN: 'Mosaic with grout...'; PL: 'Mozaika z fugą...'; CS: 'Mozaika se spárami...';
     FR: 'Mosaïque avec joints…'; DE: 'Mosaik mit Fugen...'; IT: 'Mosaico con fughe...';
     ES: 'Mosaico con juntas...'; PT: 'Mosaico com juntas...'; AF: 'Mosaïek met voegsel...'),
    (EN: 'Mosaic with grout'; PL: 'Mozaika z fugą'; CS: 'Mozaika se spárami';
     FR: 'Mosaïque avec joints'; DE: 'Mosaik mit Fugen'; IT: 'Mosaico con fughe';
     ES: 'Mosaico con juntas'; PT: 'Mosaico com juntas'; AF: 'Mosaïek met voegsel'),
    (EN: 'Turns the photo into irregular tiles separated by grout'; PL: 'Zamienia zdjęcie w nieregularne płytki rozdzielone fugą'; CS: 'Promění fotografii v nepravidelné dlaždice oddělené spárami';
     FR: 'Transforme la photo en carreaux irréguliers séparés par des joints'; DE: 'Verwandelt das Foto in unregelmäßige Fliesen mit Fugen dazwischen'; IT: 'Trasforma la foto in tessere irregolari separate da fughe';
     ES: 'Convierte la foto en teselas irregulares separadas por juntas'; PT: 'Transforma a fotografia em ladrilhos irregulares separados por juntas'; AF: 'Verander die foto in onreëlmatige teëls met voegsel tussenin'),
    (EN: 'Tile size (1-100):'; PL: 'Wielkość płytek (1–100):'; CS: 'Velikost dlaždic (1-100):';
     FR: 'Taille des carreaux (1-100) :'; DE: 'Fliesengröße (1-100):'; IT: 'Dimensione delle tessere (1-100):';
     ES: 'Tamaño de las teselas (1-100):'; PT: 'Tamanho dos ladrilhos (1-100):'; AF: 'Teëlgrootte (1-100):'),
    (EN: 'Irregularity (0-100):'; PL: 'Nieregularność (0–100):'; CS: 'Nepravidelnost (0-100):';
     FR: 'Irrégularité (0-100) :'; DE: 'Unregelmäßigkeit (0-100):'; IT: 'Irregolarità (0-100):';
     ES: 'Irregularidad (0-100):'; PT: 'Irregularidade (0-100):'; AF: 'Onreëlmatigheid (0-100):'),
    (EN: 'Grout width (0-100):'; PL: 'Szerokość fugi (0–100):'; CS: 'Šířka spár (0-100):';
     FR: 'Largeur des joints (0-100) :'; DE: 'Fugenbreite (0-100):'; IT: 'Larghezza delle fughe (0-100):';
     ES: 'Ancho de las juntas (0-100):'; PT: 'Largura das juntas (0-100):'; AF: 'Voegwydte (0-100):'),
    (EN: 'Grout brightness (0-100):'; PL: 'Jasność fugi (0–100):'; CS: 'Jas spár (0-100):';
     FR: 'Luminosité des joints (0-100) :'; DE: 'Fugenhelligkeit (0-100):'; IT: 'Luminosità delle fughe (0-100):';
     ES: 'Brillo de las juntas (0-100):'; PT: 'Brilho das juntas (0-100):'; AF: 'Voeghelderheid (0-100):'),
    (EN: 'Hidden message...'; PL: 'Ukrywanie wiadomości...'; CS: 'Skrytá zpráva...';
     FR: 'Message caché…'; DE: 'Versteckte Nachricht...'; IT: 'Messaggio nascosto...';
     ES: 'Mensaje oculto...'; PT: 'Mensagem oculta...'; AF: 'Versteekte boodskap...'),
    (EN: 'Hide text in the image, invisible to the eye, or read it'; PL: 'Ukrywa w obrazie tekst niewidoczny dla oka albo go odczytuje'; CS: 'Skrýt v obrázku text neviditelný okem nebo ho přečíst';
     FR: 'Cacher dans l’image un texte invisible à l’œil, ou le lire'; DE: 'Text unsichtbar im Bild verstecken oder lesen'; IT: 'Nascondi nell''immagine un testo invisibile all''occhio, o leggilo';
     ES: 'Ocultar en la imagen un texto invisible a la vista, o leerlo'; PT: 'Ocultar na imagem um texto invisível a olho nu, ou lê-lo'; AF: 'Versteek teks in die beeld, onsigbaar vir die oog, of lees dit'),
    (EN: 'Hide'; PL: 'Ukryj'; CS: 'Skrýt';
     FR: 'Cacher'; DE: 'Verstecken'; IT: 'Nascondi';
     ES: 'Ocultar'; PT: 'Ocultar'; AF: 'Versteek'),
    (EN: 'Hidden message'; PL: 'Ukrywanie wiadomości'; CS: 'Skrytá zpráva';
     FR: 'Message caché'; DE: 'Versteckte Nachricht'; IT: 'Messaggio nascosto';
     ES: 'Mensaje oculto'; PT: 'Mensagem oculta'; AF: 'Versteekte boodskap'),
    (EN: 'Message:'; PL: 'Wiadomość:'; CS: 'Zpráva:';
     FR: 'Message :'; DE: 'Nachricht:'; IT: 'Messaggio:';
     ES: 'Mensaje:'; PT: 'Mensagem:'; AF: 'Boodskap:'),
    (EN: 'Password:'; PL: 'Hasło:'; CS: 'Heslo:';
     FR: 'Mot de passe :'; DE: 'Passwort:'; IT: 'Password:';
     ES: 'Contraseña:'; PT: 'Palavra-passe:'; AF: 'Wagwoord:'),
    (EN: 'Remaining characters: %s'; PL: 'Pozostało znaków: %s'; CS: 'Zbývá znaků: %s';
     FR: 'Caractères restants : %s'; DE: 'Verbleibende Zeichen: %s'; IT: 'Caratteri rimanenti: %s';
     ES: 'Caracteres restantes: %s'; PT: 'Caracteres restantes: %s'; AF: 'Oorblywende karakters: %s'),
    (EN: 'The message is too long for this image.'; PL: 'Wiadomość jest za długa na ten obraz.'; CS: 'Zpráva je pro tento obrázek příliš dlouhá.';
     FR: 'Le message est trop long pour cette image.'; DE: 'Die Nachricht ist für dieses Bild zu lang.'; IT: 'Il messaggio è troppo lungo per questa immagine.';
     ES: 'El mensaje es demasiado largo para esta imagen.'; PT: 'A mensagem é demasiado longa para esta imagem.'; AF: 'Die boodskap is te lank vir hierdie beeld.'),
    (EN: 'Without a password, anyone with Fotografista can read the message.'; PL: 'Bez hasła wiadomość odczyta każdy, kto ma program Fotografista.'; CS: 'Bez hesla zprávu přečte každý, kdo má program Fotografista.';
     FR: 'Sans mot de passe, toute personne disposant de Fotografista peut lire le message.'; DE: 'Ohne Passwort kann jeder mit Fotografista die Nachricht lesen.'; IT: 'Senza password, chiunque abbia Fotografista può leggere il messaggio.';
     ES: 'Sin contraseña, cualquiera que tenga Fotografista puede leer el mensaje.'; PT: 'Sem palavra-passe, qualquer pessoa com o Fotografista pode ler a mensagem.'; AF: 'Sonder ''n wagwoord kan enigiemand met Fotografista die boodskap lees.'),
    (EN: 'Save as PNG or BMP. JPEG and resizing destroy the message.'; PL: 'Zapisz jako PNG albo BMP. Zapis do JPEG i zmiana rozmiaru niszczą wiadomość.'; CS: 'Uložte jako PNG nebo BMP. Uložení do JPEG a změna velikosti zprávu zničí.';
     FR: 'Enregistrez en PNG ou BMP. Le JPEG et le redimensionnement détruisent le message.'; DE: 'Als PNG oder BMP speichern. JPEG und Größenänderung zerstören die Nachricht.'; IT: 'Salva come PNG o BMP. Il JPEG e il ridimensionamento distruggono il messaggio.';
     ES: 'Guarde como PNG o BMP. El JPEG y el cambio de tamaño destruyen el mensaje.'; PT: 'Guarde como PNG ou BMP. O JPEG e o redimensionamento destroem a mensagem.'; AF: 'Stoor as PNG of BMP. JPEG en grootteverandering vernietig die boodskap.'),
    (EN: 'Read'; PL: 'Odczytaj'; CS: 'Přečíst';
     FR: 'Lire'; DE: 'Lesen'; IT: 'Leggi';
     ES: 'Leer'; PT: 'Ler'; AF: 'Lees'),
    (EN: 'Hidden message found.'; PL: 'Znaleziono ukrytą wiadomość.'; CS: 'Skrytá zpráva nalezena.';
     FR: 'Message caché trouvé.'; DE: 'Versteckte Nachricht gefunden.'; IT: 'Messaggio nascosto trovato.';
     ES: 'Mensaje oculto encontrado.'; PT: 'Mensagem oculta encontrada.'; AF: 'Versteekte boodskap gevind.'),
    (EN: 'No hidden message, or wrong password.'; PL: 'Brak ukrytej wiadomości albo złe hasło.'; CS: 'Žádná skrytá zpráva nebo špatné heslo.';
     FR: 'Aucun message caché, ou mot de passe incorrect.'; DE: 'Keine versteckte Nachricht oder falsches Passwort.'; IT: 'Nessun messaggio nascosto o password errata.';
     ES: 'No hay mensaje oculto o la contraseña es incorrecta.'; PT: 'Nenhuma mensagem oculta ou palavra-passe incorreta.'; AF: 'Geen versteekte boodskap nie, of verkeerde wagwoord.'),
    (EN: 'Repeat'; PL: 'Powtórz'; CS: 'Opakovat';
     FR: 'Répéter'; DE: 'Erneut anwenden'; IT: 'Ripeti';
     ES: 'Repetir'; PT: 'Repetir'; AF: 'Herhaal'),
    (EN: 'Apply the last effect again with the same settings'; PL: 'Nakłada ostatni efekt jeszcze raz z tymi samymi ustawieniami'; CS: 'Použije poslední efekt znovu se stejným nastavením';
     FR: 'Applique de nouveau le dernier effet avec les mêmes réglages'; DE: 'Wendet den letzten Effekt mit denselben Einstellungen erneut an'; IT: 'Applica di nuovo l''ultimo effetto con le stesse impostazioni';
     ES: 'Aplica de nuevo el último efecto con los mismos ajustes'; PT: 'Aplica novamente o último efeito com as mesmas definições'; AF: 'Pas die laaste effek weer toe met dieselfde instellings'),
    (EN: 'EXIF data frame...'; PL: 'Ramka z danymi EXIF...'; CS: 'Rámeček s daty EXIF...';
     FR: 'Cadre avec données EXIF...'; DE: 'Rahmen mit EXIF-Daten...'; IT: 'Cornice con dati EXIF...';
     ES: 'Marco con datos EXIF...'; PT: 'Moldura com dados EXIF...'; AF: 'Raam met EXIF-data...'),
    (EN: 'EXIF data frame'; PL: 'Ramka z danymi EXIF'; CS: 'Rámeček s daty EXIF';
     FR: 'Cadre avec données EXIF'; DE: 'Rahmen mit EXIF-Daten'; IT: 'Cornice con dati EXIF';
     ES: 'Marco con datos EXIF'; PT: 'Moldura com dados EXIF'; AF: 'Raam met EXIF-data'),
    (EN: 'Frame with the camera, lens and exposure from EXIF under the photo'; PL: 'Ramka z aparatem, obiektywem i ekspozycją z EXIF pod zdjęciem'; CS: 'Rámeček s fotoaparátem, objektivem a expozicí z EXIF pod fotografií';
     FR: 'Cadre avec l’appareil, l’objectif et l’exposition EXIF sous la photo'; DE: 'Rahmen mit Kamera, Objektiv und Belichtung aus EXIF unter dem Foto'; IT: 'Cornice con fotocamera, obiettivo ed esposizione da EXIF sotto la foto';
     ES: 'Marco con la cámara, el objetivo y la exposición de EXIF bajo la foto'; PT: 'Moldura com a câmara, a objetiva e a exposição do EXIF sob a fotografia'; AF: 'Raam met die kamera, lens en beligting uit EXIF onder die foto'),
    (EN: 'Text size'; PL: 'Wielkość napisu'; CS: 'Velikost textu';
     FR: 'Taille du texte'; DE: 'Textgröße'; IT: 'Dimensione del testo';
     ES: 'Tamaño del texto'; PT: 'Tamanho do texto'; AF: 'Teksgrootte'),
    (EN: 'Frame colour'; PL: 'Kolor ramki'; CS: 'Barva rámečku';
     FR: 'Couleur du cadre'; DE: 'Rahmenfarbe'; IT: 'Colore della cornice';
     ES: 'Color del marco'; PT: 'Cor da moldura'; AF: 'Raamkleur'),
    (EN: 'Image from letters...'; PL: 'Obraz z liter...'; CS: 'Obraz z písmen...';
     FR: 'Image en lettres...'; DE: 'Bild aus Buchstaben...'; IT: 'Immagine di lettere...';
     ES: 'Imagen de letras...'; PT: 'Imagem de letras...'; AF: 'Beeld van letters...'),
    (EN: 'Image from letters'; PL: 'Obraz z liter'; CS: 'Obraz z písmen';
     FR: 'Image en lettres'; DE: 'Bild aus Buchstaben'; IT: 'Immagine di lettere';
     ES: 'Imagen de letras'; PT: 'Imagem de letras'; AF: 'Beeld van letters'),
    (EN: 'The photo redrawn with letters and symbols'; PL: 'Zdjęcie przerysowane literami i symbolami'; CS: 'Fotografie překreslená písmeny a symboly';
     FR: 'La photo redessinée avec des lettres et des symboles'; DE: 'Das Foto aus Buchstaben und Symbolen neu gezeichnet'; IT: 'La foto ridisegnata con lettere e simboli';
     ES: 'La foto redibujada con letras y símbolos'; PT: 'A fotografia redesenhada com letras e símbolos'; AF: 'Die foto oorgeteken met letters en simbole'),
    (EN: 'Character size'; PL: 'Wielkość znaku'; CS: 'Velikost znaku';
     FR: 'Taille des caractères'; DE: 'Zeichengröße'; IT: 'Dimensione dei caratteri';
     ES: 'Tamaño de carácter'; PT: 'Tamanho do carácter'; AF: 'Karaktergrootte'),
    (EN: 'Characters'; PL: 'Znaki'; CS: 'Znaky';
     FR: 'Caractères'; DE: 'Zeichen'; IT: 'Caratteri';
     ES: 'Caracteres'; PT: 'Caracteres'; AF: 'Karakters'),
    (EN: 'Colours'; PL: 'Kolory'; CS: 'Barvy';
     FR: 'Couleurs'; DE: 'Farben'; IT: 'Colori';
     ES: 'Colores'; PT: 'Cores'; AF: 'Kleure'),
    (EN: 'Symbols'; PL: 'Symbole'; CS: 'Symboly';
     FR: 'Symboles'; DE: 'Symbole'; IT: 'Simboli';
     ES: 'Símbolos'; PT: 'Símbolos'; AF: 'Simbole'),
    (EN: 'Letters and digits'; PL: 'Litery i cyfry'; CS: 'Písmena a číslice';
     FR: 'Lettres et chiffres'; DE: 'Buchstaben und Ziffern'; IT: 'Lettere e cifre';
     ES: 'Letras y dígitos'; PT: 'Letras e algarismos'; AF: 'Letters en syfers'),
    (EN: 'Blocks'; PL: 'Bloki'; CS: 'Bloky';
     FR: 'Blocs'; DE: 'Blöcke'; IT: 'Blocchi';
     ES: 'Bloques'; PT: 'Blocos'; AF: 'Blokke'),
    (EN: 'Black on white'; PL: 'Czarne na białym'; CS: 'Černé na bílém';
     FR: 'Noir sur blanc'; DE: 'Schwarz auf Weiß'; IT: 'Nero su bianco';
     ES: 'Negro sobre blanco'; PT: 'Preto sobre branco'; AF: 'Swart op wit'),
    (EN: 'White on black'; PL: 'Białe na czarnym'; CS: 'Bílé na černém';
     FR: 'Blanc sur noir'; DE: 'Weiß auf Schwarz'; IT: 'Bianco su nero';
     ES: 'Blanco sobre negro'; PT: 'Branco sobre preto'; AF: 'Wit op swart'),
    (EN: 'Photo colours on black'; PL: 'W kolorach zdjęcia na czarnym'; CS: 'V barvách fotografie na černém';
     FR: 'Couleurs de la photo sur noir'; DE: 'In Fotofarben auf Schwarz'; IT: 'Colori della foto su nero';
     ES: 'Colores de la foto sobre negro'; PT: 'Cores da fotografia sobre preto'; AF: 'Fotokleure op swart'),
    (EN: 'Binary characters'; PL: 'Znaki binarne'; CS: 'Binární znaky';
     FR: 'Caractères binaires'; DE: 'Binärzeichen'; IT: 'Caratteri binari';
     ES: 'Caracteres binarios'; PT: 'Caracteres binários'; AF: 'Binêre karakters'),
    (EN: 'Photo colours on white'; PL: 'W kolorach zdjęcia na białym'; CS: 'V barvách fotografie na bílém';
     FR: 'Couleurs de la photo sur blanc'; DE: 'In Fotofarben auf Weiß'; IT: 'Colori della foto su bianco';
     ES: 'Colores de la foto sobre blanco'; PT: 'Cores da fotografia sobre branco'; AF: 'Fotokleure op wit'),
    (EN: 'Spotlight...'; PL: 'Reflektor...'; CS: 'Reflektor...';
     FR: 'Projecteur…'; DE: 'Scheinwerfer...'; IT: 'Riflettore...';
     ES: 'Foco...'; PT: 'Projetor...'; AF: 'Kollig...'),
    (EN: 'Spotlight'; PL: 'Reflektor'; CS: 'Reflektor';
     FR: 'Projecteur'; DE: 'Scheinwerfer'; IT: 'Riflettore';
     ES: 'Foco'; PT: 'Projetor'; AF: 'Kollig'),
    (EN: 'Light on a point clicked in the preview, the rest of the image darker'; PL: 'Światło na punkcie klikniętym w podglądzie, reszta zdjęcia ciemniejsza'; CS: 'Světlo na bodě, na který klepnete v náhledu, zbytek obrázku tmavší';
     FR: 'Lumière sur un point cliqué dans l’aperçu, le reste de l’image plus sombre'; DE: 'Licht auf einem in der Vorschau angeklickten Punkt, der Rest des Bildes dunkler'; IT: 'Luce su un punto cliccato nell''anteprima, il resto dell''immagine più scuro';
     ES: 'Luz sobre un punto en el que se hace clic en la vista previa, el resto de la imagen más oscuro'; PT: 'Luz num ponto clicado na pré-visualização, o resto da imagem mais escuro'; AF: 'Lig op ''n punt waarop in die voorskou geklik is, die res van die beeld donkerder'),
    (EN: 'Exposure (0-200%):'; PL: 'Naświetlenie (0–200%):'; CS: 'Expozice (0-200%):';
     FR: 'Exposition (0-200%) :'; DE: 'Belichtung (0-200%):'; IT: 'Esposizione (0-200%):';
     ES: 'Exposición (0-200%):'; PT: 'Exposição (0-200%):'; AF: 'Beligting (0-200%):'),
    (EN: 'Ambient light (0-100%):'; PL: 'Otoczenie (0–100%):'; CS: 'Okolní světlo (0-100%):';
     FR: 'Lumière ambiante (0-100%) :'; DE: 'Umgebungslicht (0-100%):'; IT: 'Luce ambiente (0-100%):';
     ES: 'Luz ambiental (0-100%):'; PT: 'Luz ambiente (0-100%):'; AF: 'Omgewingslig (0-100%):'),
    (EN: 'Light (0-100%):'; PL: 'Światło (0–100%):'; CS: 'Světlo (0-100%):';
     FR: 'Lumière (0-100%) :'; DE: 'Licht (0-100%):'; IT: 'Luce (0-100%):';
     ES: 'Luz (0-100%):'; PT: 'Luz (0-100%):'; AF: 'Lig (0-100%):'),
    (EN: 'Reach (1-100):'; PL: 'Zasięg (1–100):'; CS: 'Dosah (1-100):';
     FR: 'Portée (1-100) :'; DE: 'Reichweite (1-100):'; IT: 'Portata (1-100):';
     ES: 'Alcance (1-100):'; PT: 'Alcance (1-100):'; AF: 'Bereik (1-100):'),
    (EN: 'Edge softness (0-100):'; PL: 'Miękkość brzegu (0–100):'; CS: 'Měkkost okraje (0-100):';
     FR: 'Douceur du bord (0-100) :'; DE: 'Randweichheit (0-100):'; IT: 'Morbidezza del bordo (0-100):';
     ES: 'Suavidad del borde (0-100):'; PT: 'Suavidade da margem (0-100):'; AF: 'Randsagtheid (0-100):'),
    (EN: 'Lamp height (0-90°):'; PL: 'Wysokość lampy (0–90°):'; CS: 'Výška lampy (0-90°):';
     FR: 'Hauteur de la lampe (0-90°) :'; DE: 'Lampenhöhe (0-90°):'; IT: 'Altezza della lampada (0-90°):';
     ES: 'Altura de la lámpara (0-90°):'; PT: 'Altura da lâmpada (0-90°):'; AF: 'Lamphoogte (0-90°):'),
    (EN: 'Light colour:'; PL: 'Kolor światła:'; CS: 'Barva světla:';
     FR: 'Couleur de la lumière :'; DE: 'Lichtfarbe:'; IT: 'Colore della luce:';
     ES: 'Color de la luz:'; PT: 'Cor da luz:'; AF: 'Ligkleur:'),
    (EN: 'Ambient colour:'; PL: 'Kolor otoczenia:'; CS: 'Barva okolí:';
     FR: 'Couleur ambiante :'; DE: 'Umgebungsfarbe:'; IT: 'Colore ambiente:';
     ES: 'Color ambiental:'; PT: 'Cor ambiente:'; AF: 'Omgewingskleur:'),
    (EN: 'Light bulb'; PL: 'Żarówka'; CS: 'Žárovka';
     FR: 'Ampoule'; DE: 'Glühbirne'; IT: 'Lampadina';
     ES: 'Bombilla'; PT: 'Lâmpada incandescente'; AF: 'Gloeilamp'),
    (EN: 'Candle'; PL: 'Świeca'; CS: 'Svíčka';
     FR: 'Bougie'; DE: 'Kerze'; IT: 'Candela';
     ES: 'Vela'; PT: 'Vela'; AF: 'Kers'),
    (EN: 'Cool'; PL: 'Chłodny'; CS: 'Studená';
     FR: 'Froide'; DE: 'Kalt'; IT: 'Fredda';
     ES: 'Fría'; PT: 'Fria'; AF: 'Koel'),
    (EN: 'Beam spread (1-90°):'; PL: 'Rozwarcie snopa (1–90°):'; CS: 'Rozevření kužele (1-90°):';
     FR: 'Ouverture du faisceau (1-90°) :'; DE: 'Abstrahlwinkel (1-90°):'; IT: 'Apertura del fascio (1-90°):';
     ES: 'Apertura del haz (1-90°):'; PT: 'Abertura do feixe (1-90°):'; AF: 'Bundelwydte (1-90°):'),
    (EN: 'Auto brightness'; PL: 'Automatyczna jasność'; CS: 'Automatický jas';
     FR: 'Luminosité automatique'; DE: 'Auto-Helligkeit'; IT: 'Luminosità automatica';
     ES: 'Brillo automático'; PT: 'Luminosidade automática'; AF: 'Outomatiese helderheid'),
    (EN: 'Lightens or darkens the midtones, black, white and colours unchanged'; PL: 'Rozjaśnia albo przyciemnia półtony, czerń, biel i kolory bez zmian'; CS: 'Zesvětlí nebo ztmaví střední tóny, černá, bílá a barvy beze změny';
     FR: 'Éclaircit ou assombrit les tons moyens, noir, blanc et couleurs inchangés'; DE: 'Hellt die Mitteltöne auf oder dunkelt sie ab, Schwarz, Weiß und Farben unverändert'; IT: 'Schiarisce o scurisce i toni medi, nero, bianco e colori invariati';
     ES: 'Aclara u oscurece los medios tonos, negro, blanco y colores sin cambios'; PT: 'Clareia ou escurece os meios-tons, preto, branco e cores inalterados'; AF: 'Maak die middeltone ligter of donkerder, swart, wit en kleure onveranderd'),
    (EN: 'Saturation brush'; PL: 'Pędzel nasycenia'; CS: 'Štětec sytosti';
     FR: 'Pinceau de saturation'; DE: 'Sättigungspinsel'; IT: 'Pennello saturazione';
     ES: 'Pincel de saturación'; PT: 'Pincel de saturação'; AF: 'Versadigingskwas'),
    (EN: 'Saturate'; PL: 'Nasycanie'; CS: 'Sycení';
     FR: 'Saturer'; DE: 'Sättigen'; IT: 'Satura';
     ES: 'Saturar'; PT: 'Saturar'; AF: 'Versadig'),
    (EN: 'Desaturate'; PL: 'Odbarwianie'; CS: 'Odbarvení';
     FR: 'Désaturer'; DE: 'Entsättigen'; IT: 'Desatura';
     ES: 'Desaturar'; PT: 'Dessaturar'; AF: 'Ontversadig'),
    (EN: 'Clarity...'; PL: 'Przejrzystość...'; CS: 'Čistota...';
     FR: 'Clarté…'; DE: 'Klarheit...'; IT: 'Chiarezza...';
     ES: 'Claridad...'; PT: 'Claridade...'; AF: 'Duidelikheid...'),
    (EN: 'Clarity'; PL: 'Przejrzystość'; CS: 'Čistota';
     FR: 'Clarté'; DE: 'Klarheit'; IT: 'Chiarezza';
     ES: 'Claridad'; PT: 'Claridade'; AF: 'Duidelikheid'),
    (EN: 'Brings out texture and depth in the midtones'; PL: 'Wydobywa fakturę i bryłę w półtonach'; CS: 'Zvýrazní texturu a plasticitu ve středních tónech';
     FR: 'Fait ressortir la texture et le relief dans les tons moyens'; DE: 'Hebt Struktur und Tiefe in den Mitteltönen hervor'; IT: 'Fa risaltare texture e profondità nei mezzitoni';
     ES: 'Realza la textura y la profundidad en los medios tonos'; PT: 'Realça a textura e a profundidade nos meios-tons'; AF: 'Bring tekstuur en diepte in die middeltone na vore'),
    (EN: 'Load from file...'; PL: 'Wczytaj z pliku...'; CS: 'Načíst ze souboru...';
     FR: 'Charger depuis un fichier…'; DE: 'Aus Datei laden...'; IT: 'Carica da file...';
     ES: 'Cargar desde archivo...'; PT: 'Carregar de ficheiro...'; AF: 'Laai uit lêer...'),
    (EN: 'Save to file...'; PL: 'Zapisz do pliku...'; CS: 'Uložit do souboru...';
     FR: 'Enregistrer dans un fichier…'; DE: 'In Datei speichern...'; IT: 'Salva su file...';
     ES: 'Guardar en archivo...'; PT: 'Guardar num ficheiro...'; AF: 'Stoor na lêer...'),
    (EN: 'Text files'; PL: 'Pliki tekstowe'; CS: 'Textové soubory';
     FR: 'Fichiers texte'; DE: 'Textdateien'; IT: 'File di testo';
     ES: 'Archivos de texto'; PT: 'Ficheiros de texto'; AF: 'Tekslêers'),
    (EN: 'The file is too large for this image. File size: %s B, the image holds %s B.'; PL: 'Plik jest za duży dla tego obrazu. Rozmiar pliku: %s B, w obrazie mieści się %s B.'; CS: 'Soubor je pro tento obrázek příliš velký. Velikost souboru: %s B, obrázek pojme %s B.';
     FR: 'Le fichier est trop volumineux pour cette image. Taille du fichier : %s o, capacité de l’image : %s o.'; DE: 'Die Datei ist für dieses Bild zu groß. Dateigröße: %s B, das Bild fasst %s B.'; IT: 'Il file è troppo grande per questa immagine. Dimensione del file: %s B, capacità dell''immagine: %s B.';
     ES: 'El archivo es demasiado grande para esta imagen. Tamaño del archivo: %s B, capacidad de la imagen: %s B.'; PT: 'O ficheiro é demasiado grande para esta imagem. Tamanho do ficheiro: %s B, capacidade da imagem: %s B.'; AF: 'Die lêer is te groot vir hierdie beeld. Lêergrootte: %s B, die beeld hou %s B.'),
    (EN: 'Smart lasso'; PL: 'Lasso magnetyczne'; CS: 'Magnetické laso';
     FR: 'Lasso magnétique'; DE: 'Magnetisches Lasso'; IT: 'Lazo magnetico';
     ES: 'Lazo magnético'; PT: 'Laço magnético'; AF: 'Magnetiese lasso'),
    (EN: 'Edge range'; PL: 'Zasięg krawędzi'; CS: 'Dosah hrany';
     FR: 'Portée des contours'; DE: 'Kantenreichweite'; IT: 'Raggio dei bordi';
     ES: 'Alcance del borde'; PT: 'Alcance do contorno'; AF: 'Randbereik'),
    (EN: 'Select by colour or tones...'; PL: 'Zaznaczanie koloru lub tonów...'; CS: 'Vybrat barvu nebo tóny...';
     FR: 'Sélectionner une couleur ou des tons…'; DE: 'Farbe oder Tonwerte auswählen...'; IT: 'Seleziona colore o toni...';
     ES: 'Seleccionar color o tonos...'; PT: 'Selecionar cor ou tons...'; AF: 'Kies kleur of tone...'),
    (EN: 'Select by colour or tones'; PL: 'Zaznaczanie koloru lub tonów'; CS: 'Vybrat barvu nebo tóny';
     FR: 'Sélectionner une couleur ou des tons'; DE: 'Farbe oder Tonwerte auswählen'; IT: 'Seleziona colore o toni';
     ES: 'Seleccionar color o tonos'; PT: 'Selecionar cor ou tons'; AF: 'Kies kleur of tone'),
    (EN: 'Mode'; PL: 'Tryb'; CS: 'Režim';
     FR: 'Mode'; DE: 'Modus'; IT: 'Modalità';
     ES: 'Modo'; PT: 'Modo'; AF: 'Modus'),
    (EN: 'Dimmed photo'; PL: 'Przyciemnione zdjęcie'; CS: 'Ztmavená fotografie';
     FR: 'Photo assombrie'; DE: 'Abgedunkeltes Foto'; IT: 'Foto scurita';
     ES: 'Foto oscurecida'; PT: 'Fotografia escurecida'; AF: 'Verdonkerde foto'),
    (EN: 'Click picks a colour, Shift adds, Alt subtracts'; PL: 'Kliknięcie wybiera kolor, z Shift dodaje, z Alt odejmuje'; CS: 'Klepnutí vybere barvu, se Shift přidá, s Alt odebere';
     FR: 'Un clic choisit la couleur, avec Maj l’ajoute, avec Alt la retire'; DE: 'Klick wählt eine Farbe, mit Umschalt hinzufügen, mit Alt abziehen'; IT: 'Il clic sceglie un colore, con Maiusc lo aggiunge, con Alt lo sottrae';
     ES: 'El clic elige un color, con Mayús lo añade, con Alt lo resta'; PT: 'O clique escolhe uma cor, com Shift adiciona, com Alt subtrai'; AF: 'Klik kies ''n kleur, met Shift word dit bygevoeg, met Alt afgetrek'),
    (EN: 'Blemish removal'; PL: 'Usuwanie skaz'; CS: 'Odstranění vad';
     FR: 'Suppression des défauts'; DE: 'Makel entfernen'; IT: 'Rimozione imperfezioni';
     ES: 'Eliminación de defectos'; PT: 'Remoção de imperfeições'; AF: 'Verwyder letsels'),
    (EN: 'Blemish removal...'; PL: 'Usuwanie skaz...'; CS: 'Odstranění vad...';
     FR: 'Suppression des défauts…'; DE: 'Makel entfernen...'; IT: 'Rimozione imperfezioni...';
     ES: 'Eliminación de defectos...'; PT: 'Remoção de imperfeições...'; AF: 'Verwyder letsels...'),
    (EN: 'Click or paint over the whole blemish'; PL: 'Kliknąć albo zamalować całą skazę'; CS: 'Klepněte na vadu nebo ji celou přetřete';
     FR: 'Cliquez sur le défaut ou peignez-le en entier'; DE: 'Auf den Makel klicken oder ihn ganz übermalen'; IT: 'Fare clic o dipingere su tutta l’imperfezione';
     ES: 'Haga clic o pinte sobre todo el defecto'; PT: 'Clique ou pinte sobre toda a imperfeição'; AF: 'Klik of verf oor die hele letsel'),
    (EN: 'Alt+click picks the source, dragging clones'; PL: 'Alt+kliknięcie wskazuje źródło, przeciąganie klonuje'; CS: 'Alt+klepnutí určí zdroj, tažení klonuje';
     FR: 'Alt+clic choisit la source, le glissement clone'; DE: 'Alt+Klick wählt die Quelle, Ziehen klont'; IT: 'Alt+clic sceglie l’origine, il trascinamento clona';
     ES: 'Alt+clic elige el origen, al arrastrar se clona'; PT: 'Alt+clique escolhe a origem, arrastar clona'; AF: 'Alt+klik kies die bron, sleep kloon'),
    (EN: 'Remove spots, blemishes and scratches'; PL: 'Usuwa plamki, skazy i rysy'; CS: 'Odstranit skvrny, vady a škrábance';
     FR: 'Supprimer les taches, les défauts et les rayures'; DE: 'Flecken, Makel und Kratzer entfernen'; IT: 'Rimuovi macchie, imperfezioni e graffi';
     ES: 'Eliminar manchas, defectos y arañazos'; PT: 'Remover manchas, imperfeições e riscos'; AF: 'Verwyder vlekke, letsels en skrape'),
    (EN: 'Spots and blemishes'; PL: 'Plamy i pryszcze'; CS: 'Skvrny a pupínky';
     FR: 'Taches et boutons'; DE: 'Flecken und Pickel'; IT: 'Macchie e brufoli';
     ES: 'Manchas y granos'; PT: 'Manchas e borbulhas'; AF: 'Vlekke en puisies'),
    (EN: 'Scratches and cracks'; PL: 'Rysy i pęknięcia'; CS: 'Škrábance a praskliny';
     FR: 'Rayures et craquelures'; DE: 'Kratzer und Risse'; IT: 'Graffi e crepe';
     ES: 'Arañazos y grietas'; PT: 'Riscos e fissuras'; AF: 'Skrape en krake'),
    (EN: 'New selection'; PL: 'Nowe'; CS: 'Nový výběr';
     FR: 'Nouvelle sélection'; DE: 'Neue Auswahl'; IT: 'Nuova selezione';
     ES: 'Nueva selección'; PT: 'Nova seleção'; AF: 'Nuwe seleksie'),
    (EN: 'Add (A)'; PL: 'Dodaj (A)'; CS: 'Přidat (A)';
     FR: 'Ajouter (A)'; DE: 'Hinzufügen (A)'; IT: 'Aggiungi (A)';
     ES: 'Añadir (A)'; PT: 'Adicionar (A)'; AF: 'Voeg by (A)'),
    (EN: 'Subtract (S)'; PL: 'Odejmij (S)'; CS: 'Odebrat (S)';
     FR: 'Soustraire (S)'; DE: 'Abziehen (S)'; IT: 'Sottrai (S)';
     ES: 'Restar (S)'; PT: 'Subtrair (S)'; AF: 'Trek af (S)'),
    (EN: 'Edge softness'; PL: 'Miękkość krawędzi'; CS: 'Měkkost okraje';
     FR: 'Douceur du bord'; DE: 'Randweichheit'; IT: 'Morbidezza del bordo';
     ES: 'Suavidad del borde'; PT: 'Suavidade da margem'; AF: 'Randsagtheid'),
    (EN: 'Temperature (cooler - warmer):'; PL: 'Temperatura (zimniej — cieplej):'; CS: 'Teplota (chladnější - teplejší):';
     FR: 'Température (plus froid - plus chaud) :'; DE: 'Temperatur (kühler – wärmer):'; IT: 'Temperatura (più fredda - più calda):';
     ES: 'Temperatura (más fría - más cálida):'; PT: 'Temperatura (mais fria - mais quente):'; AF: 'Temperatuur (koeler - warmer):'),
    (EN: 'Tint (green - magenta):'; PL: 'Zabarwienie (zieleń — magenta):'; CS: 'Zabarvení (zelená - purpurová):';
     FR: 'Dominante (vert - magenta) :'; DE: 'Tönung (Grün – Magenta):'; IT: 'Tinta (verde - magenta):';
     ES: 'Matiz (verde - magenta):'; PT: 'Matiz (verde - magenta):'; AF: 'Kleursweem (groen - magenta):'),
    (EN: 'Grain size (%):'; PL: 'Wielkość ziarna (%):'; CS: 'Velikost zrna (%):';
     FR: 'Taille du grain (%) :'; DE: 'Korngröße (%):'; IT: 'Dimensione della grana (%):';
     ES: 'Tamaño del grano (%):'; PT: 'Tamanho do grão (%):'; AF: 'Korrelgrootte (%):'),
    (EN: 'Look from LUT file (.cube)...'; PL: 'Wygląd z pliku LUT (.cube)...'; CS: 'Vzhled ze souboru LUT (.cube)...';
     FR: 'Rendu depuis un fichier LUT (.cube)…'; DE: 'Look aus LUT-Datei (.cube)...'; IT: 'Aspetto da file LUT (.cube)...';
     ES: 'Aspecto desde archivo LUT (.cube)...'; PT: 'Aspeto a partir de ficheiro LUT (.cube)...'; AF: 'Voorkoms uit LUT-lêer (.cube)...'),
    (EN: 'Look from LUT file (.cube)'; PL: 'Wygląd z pliku LUT (.cube)'; CS: 'Vzhled ze souboru LUT (.cube)';
     FR: 'Rendu depuis un fichier LUT (.cube)'; DE: 'Look aus LUT-Datei (.cube)'; IT: 'Aspetto da file LUT (.cube)';
     ES: 'Aspecto desde archivo LUT (.cube)'; PT: 'Aspeto a partir de ficheiro LUT (.cube)'; AF: 'Voorkoms uit LUT-lêer (.cube)'),
    (EN: 'Apply a ready-made colour look from a .cube file'; PL: 'Nadaje zdjęciu gotowy wygląd kolorów z pliku .cube'; CS: 'Použít hotový barevný vzhled ze souboru .cube';
     FR: 'Appliquer un rendu de couleurs prêt à l’emploi depuis un fichier .cube'; DE: 'Einen fertigen Farblook aus einer .cube-Datei anwenden'; IT: 'Applica un aspetto cromatico già pronto da un file .cube';
     ES: 'Aplicar un aspecto de color ya preparado desde un archivo .cube'; PT: 'Aplicar um aspeto de cor já preparado a partir de um ficheiro .cube'; AF: 'Pas ''n klaargemaakte kleurvoorkoms uit ''n .cube-lêer toe'),
    (EN: 'Note: this table strongly increases contrast (may be intended for Log video).'; PL: 'Uwaga: ta tablica mocno zwiększa kontrast (może być przeznaczona do filmów w profilu Log).'; CS: 'Upozornění: tato tabulka výrazně zvyšuje kontrast (může být určena pro video v profilu Log).';
     FR: 'Remarque : cette table augmente fortement le contraste (elle est peut-être destinée à la vidéo Log).'; DE: 'Hinweis: Diese Tabelle erhöht den Kontrast stark (eventuell für Log-Videos bestimmt).'; IT: 'Nota: questa tabella aumenta molto il contrasto (potrebbe essere destinata a video Log).';
     ES: 'Nota: esta tabla aumenta mucho el contraste (puede estar destinada a vídeo Log).'; PT: 'Nota: esta tabela aumenta muito o contraste (pode destinar-se a vídeo Log).'; AF: 'Let wel: hierdie tabel verhoog die kontras sterk (dalk vir Log-video bedoel).'),
    (EN: 'This file contains both a 1D and a 3D table (unsupported).'; PL: 'Plik zawiera jednocześnie tablicę 1D i 3D (nieobsługiwane).'; CS: 'Soubor obsahuje současně tabulku 1D i 3D (nepodporováno).';
     FR: 'Le fichier contient à la fois une table 1D et une table 3D (non pris en charge).'; DE: 'Die Datei enthält sowohl eine 1D- als auch eine 3D-Tabelle (nicht unterstützt).'; IT: 'Il file contiene sia una tabella 1D sia una 3D (non supportato).';
     ES: 'El archivo contiene a la vez una tabla 1D y una 3D (no compatible).'; PT: 'O ficheiro contém simultaneamente uma tabela 1D e uma 3D (não suportado).'; AF: 'Die lêer bevat beide ''n 1D- en ''n 3D-tabel (nie ondersteun nie).'),
    (EN: 'Unsupported table size (3D: 2-65, 1D: 2-65536).'; PL: 'Nieobsługiwana wielkość tablicy (3D: 2–65, 1D: 2–65536).'; CS: 'Nepodporovaná velikost tabulky (3D: 2–65, 1D: 2–65536).';
     FR: 'Taille de table non prise en charge (3D : 2–65, 1D : 2–65536).'; DE: 'Nicht unterstützte Tabellengröße (3D: 2–65, 1D: 2–65536).'; IT: 'Dimensione della tabella non supportata (3D: 2–65, 1D: 2–65536).';
     ES: 'Tamaño de tabla no compatible (3D: 2–65, 1D: 2–65536).'; PT: 'Tamanho de tabela não suportado (3D: 2–65, 1D: 2–65536).'; AF: 'Tabelgrootte word nie ondersteun nie (3D: 2–65, 1D: 2–65536).'),
    (EN: 'Invalid .cube file: invalid input range.'; PL: 'Nieprawidłowy plik .cube: błędny zakres wejściowy.'; CS: 'Neplatný soubor .cube: chybný vstupní rozsah.';
     FR: 'Fichier .cube invalide : plage d’entrée incorrecte.'; DE: 'Ungültige .cube-Datei: falscher Eingabebereich.'; IT: 'File .cube non valido: intervallo di ingresso errato.';
     ES: 'Archivo .cube no válido: rango de entrada incorrecto.'; PT: 'Ficheiro .cube inválido: intervalo de entrada incorreto.'; AF: 'Ongeldige .cube-lêer: verkeerde invoerbereik.'),
    (EN: 'Invalid .cube file: invalid number in colour table.'; PL: 'Nieprawidłowy plik .cube: błędna liczba w tablicy kolorów.'; CS: 'Neplatný soubor .cube: chybné číslo v tabulce barev.';
     FR: 'Fichier .cube invalide : nombre incorrect dans la table de couleurs.'; DE: 'Ungültige .cube-Datei: ungültige Zahl in der Farbtabelle.'; IT: 'File .cube non valido: numero errato nella tabella dei colori.';
     ES: 'Archivo .cube no válido: número incorrecto en la tabla de colores.'; PT: 'Ficheiro .cube inválido: número incorreto na tabela de cores.'; AF: 'Ongeldige .cube-lêer: ongeldige getal in die kleurtabel.'),
    (EN: 'Invalid .cube file: missing LUT size.'; PL: 'Nieprawidłowy plik .cube: brak wielkości tablicy.'; CS: 'Neplatný soubor .cube: chybí velikost tabulky.';
     FR: 'Fichier .cube invalide : taille de la table absente.'; DE: 'Ungültige .cube-Datei: Tabellengröße fehlt.'; IT: 'File .cube non valido: manca la dimensione della tabella.';
     ES: 'Archivo .cube no válido: falta el tamaño de la tabla.'; PT: 'Ficheiro .cube inválido: falta o tamanho da tabela.'; AF: 'Ongeldige .cube-lêer: tabelgrootte ontbreek.'),
    (EN: 'Invalid .cube file: wrong number of entries in the table.'; PL: 'Nieprawidłowy plik .cube: tablica ma za mało albo za dużo pozycji.'; CS: 'Neplatný soubor .cube: nesprávný počet položek v tabulce.';
     FR: 'Fichier .cube invalide : nombre d’entrées de la table incorrect.'; DE: 'Ungültige .cube-Datei: falsche Anzahl von Einträgen in der Tabelle.'; IT: 'File .cube non valido: numero di voci della tabella errato.';
     ES: 'Archivo .cube no válido: cantidad incorrecta de entradas en la tabla.'; PT: 'Ficheiro .cube inválido: quantidade incorreta de entradas na tabela.'; AF: 'Ongeldige .cube-lêer: verkeerde aantal inskrywings in die tabel.'),
    (EN: 'Object removal'; PL: 'Usuwanie obiektów'; CS: 'Odstranění objektů';
     FR: 'Suppression d’objets'; DE: 'Objekte entfernen'; IT: 'Rimozione oggetti';
     ES: 'Eliminación de objetos'; PT: 'Remoção de objetos'; AF: 'Verwyder voorwerpe'),
    (EN: 'Remove'; PL: 'Usuń'; CS: 'Odstranit';
     FR: 'Supprimer'; DE: 'Entfernen'; IT: 'Rimuovi';
     ES: 'Eliminar'; PT: 'Remover'; AF: 'Verwyder'),
    (EN: 'Clear'; PL: 'Wyczyść'; CS: 'Vymazat';
     FR: 'Effacer'; DE: 'Leeren'; IT: 'Cancella';
     ES: 'Borrar'; PT: 'Limpar'; AF: 'Vee uit'),
    (EN: 'Left button paints, right erases, Enter removes'; PL: 'Lewy przycisk maluje, prawy ściera, Enter usuwa'; CS: 'Levé tlačítko maluje, pravé maže, Enter odstraní';
     FR: 'Le bouton gauche peint, le droit efface, Entrée supprime'; DE: 'Linke Taste malt, rechte radiert, Enter entfernt'; IT: 'Il pulsante sinistro dipinge, il destro cancella, Invio rimuove';
     ES: 'El botón izquierdo pinta, el derecho borra, Intro elimina'; PT: 'O botão esquerdo pinta, o direito apaga, Enter remove'; AF: 'Linkerknoppie verf, regterknoppie vee uit, Enter verwyder'),
    (EN: 'Too little background to fill the area.'; PL: 'Zbyt mało tła do wypełnienia obszaru.'; CS: 'Příliš málo pozadí k vyplnění oblasti.';
     FR: 'Arrière-plan insuffisant pour remplir la zone.'; DE: 'Zu wenig Hintergrund, um den Bereich zu füllen.'; IT: 'Sfondo insufficiente per riempire l’area.';
     ES: 'Fondo insuficiente para rellenar el área.'; PT: 'Fundo insuficiente para preencher a área.'; AF: 'Te min agtergrond om die area te vul.'),
    (EN: 'The painted area is too large to process in 32-bit mode.'; PL: 'Zamalowany obszar jest zbyt duży dla wersji 32-bitowej.'; CS: 'Zamalovaná oblast je pro 32bitovou verzi příliš velká.';
     FR: 'La zone peinte est trop grande pour la version 32 bits.'; DE: 'Der übermalte Bereich ist für die 32-Bit-Version zu groß.'; IT: 'L’area dipinta è troppo grande per la versione a 32 bit.';
     ES: 'El área pintada es demasiado grande para la versión de 32 bits.'; PT: 'A área pintada é demasiado grande para a versão de 32 bits.'; AF: 'Die geverfde area is te groot vir die 32-bis-weergawe.'),
    (EN: 'Restore old print...'; PL: 'Odnawianie starej odbitki...'; CS: 'Obnova staré fotografie...';
     FR: 'Restaurer un ancien tirage…'; DE: 'Alten Abzug auffrischen...'; IT: 'Restauro di una vecchia stampa...';
     ES: 'Restaurar copia antigua...'; PT: 'Restauro de fotografia antiga...'; AF: 'Herstel ou afdruk...'),
    (EN: 'Restore old print'; PL: 'Odnawianie starej odbitki'; CS: 'Obnova staré fotografie';
     FR: 'Restaurer un ancien tirage'; DE: 'Alten Abzug auffrischen'; IT: 'Restauro di una vecchia stampa';
     ES: 'Restaurar copia antigua'; PT: 'Restauro de fotografia antiga'; AF: 'Herstel ou afdruk'),
    (EN: 'Restores faded colours of an old print and matches a folded part'; PL: 'Przywraca wyblakłe kolory starej odbitki i wyrównuje zagiętą część'; CS: 'Obnoví vybledlé barvy staré papírové fotografie a vyrovná přehnutou část';
     FR: 'Ravive les couleurs passées d’un ancien tirage et harmonise une partie pliée'; DE: 'Frischt verblasste Farben eines alten Abzugs auf und gleicht einen geknickten Teil an'; IT: 'Ravviva i colori sbiaditi di una vecchia stampa e uniforma una parte piegata';
     ES: 'Recupera los colores desvaídos de una copia fotográfica antigua e iguala una parte doblada'; PT: 'Recupera as cores desbotadas de uma fotografia antiga em papel e uniformiza uma parte dobrada'; AF: 'Herstel verbleikte kleure van ’n ou afdruk en pas ’n gevoude deel aan'),
    (EN: 'Colour restoration (0-100):'; PL: 'Odnowienie kolorów (0–100):'; CS: 'Obnova barev (0–100):';
     FR: 'Restauration des couleurs (0-100) :'; DE: 'Farbauffrischung (0–100):'; IT: 'Recupero dei colori (0-100):';
     ES: 'Recuperación del color (0-100):'; PT: 'Recuperação das cores (0-100):'; AF: 'Kleurherstel (0-100):'),
    (EN: 'Folded part in a different colour: click a few points along the crease. Right button removes a point.'; PL: 'Zagięta część w innym kolorze: kliknąć kilka punktów wzdłuż załamania. Prawy przycisk usuwa punkt.'; CS: 'Přehnutá část v jiné barvě: klikněte na několik bodů podél přehybu. Pravé tlačítko bod odstraní.';
     FR: 'Partie pliée d’une autre couleur : cliquer sur quelques points le long du pli. Le bouton droit supprime un point.'; DE: 'Geknickter Teil in anderer Farbe: einige Punkte entlang des Knicks anklicken. Rechte Taste entfernt einen Punkt.'; IT: 'Parte piegata di un altro colore: fare clic su alcuni punti lungo la piega. Il pulsante destro rimuove un punto.';
     ES: 'Parte doblada de otro color: hacer clic en varios puntos a lo largo del pliegue. El botón derecho elimina un punto.'; PT: 'Parte dobrada com outra cor: clicar em alguns pontos ao longo da dobra. O botão direito remove um ponto.'; AF: 'Gevoude deel in ’n ander kleur: klik ’n paar punte langs die vou. Regterknoppie verwyder ’n punt.'),
    (EN: 'Remove line'; PL: 'Usuń linię'; CS: 'Odstranit čáru';
     FR: 'Supprimer la ligne'; DE: 'Linie entfernen'; IT: 'Rimuovi linea';
     ES: 'Eliminar línea'; PT: 'Remover linha'; AF: 'Verwyder lyn'),
    (EN: 'Object removal...'; PL: 'Usuwanie obiektów...'; CS: 'Odstranění objektů...';
     FR: 'Suppression d’objets…'; DE: 'Objekte entfernen...'; IT: 'Rimozione oggetti...';
     ES: 'Eliminación de objetos...'; PT: 'Remoção de objetos...'; AF: 'Verwyder voorwerpe...'),
    (EN: 'Clone brush...'; PL: 'Pędzel klonowania...'; CS: 'Štětec klonování...';
     FR: 'Pinceau de clonage…'; DE: 'Klonierpinsel...'; IT: 'Pennello clonazione...';
     ES: 'Pincel de clonación...'; PT: 'Pincel de clonagem...'; AF: 'Kloonkwas...'),
    (EN: 'Crease line'; PL: 'Linia zagięcia'; CS: 'Čára přehybu';
     FR: 'Ligne de pli'; DE: 'Knicklinie'; IT: 'Linea di piega';
     ES: 'Línea de pliegue'; PT: 'Linha da dobra'; AF: 'Voulyn'),
    (EN: 'Places of the same colour'; PL: 'Miejsca o tym samym kolorze'; CS: 'Místa se stejnou barvou';
     FR: 'Endroits de même couleur'; DE: 'Stellen gleicher Farbe'; IT: 'Punti dello stesso colore';
     ES: 'Lugares del mismo color'; PT: 'Locais com a mesma cor'; AF: 'Plekke met dieselfde kleur'),
    (EN: 'Click at least 6 places that should have the same colour, spread over the print. Right button removes a point.'; PL: 'Kliknąć co najmniej 6 miejsc, które powinny mieć ten sam kolor, na całej odbitce. Prawy przycisk usuwa punkt.'; CS: 'Klikněte alespoň na 6 míst, která mají mít stejnou barvu, po celé fotografii. Pravé tlačítko bod odstraní.';
     FR: 'Cliquer sur au moins 6 endroits qui devraient avoir la même couleur, répartis sur tout le tirage. Le bouton droit supprime un point.'; DE: 'Mindestens 6 Stellen anklicken, die dieselbe Farbe haben sollten, über den ganzen Abzug verteilt. Rechte Taste entfernt einen Punkt.'; IT: 'Fare clic su almeno 6 punti che dovrebbero avere lo stesso colore, distribuiti su tutta la stampa. Il pulsante destro rimuove un punto.';
     ES: 'Hacer clic en al menos 6 lugares que deberían tener el mismo color, repartidos por toda la copia. El botón derecho elimina un punto.'; PT: 'Clicar em pelo menos 6 locais que deveriam ter a mesma cor, distribuídos por toda a fotografia. O botão direito remove um ponto.'; AF: 'Klik minstens 6 plekke wat dieselfde kleur moet hê, oor die hele afdruk versprei. Regterknoppie verwyder ’n punt.'),
    (EN: 'Remove points'; PL: 'Usuń punkty'; CS: 'Odstranit body';
     FR: 'Supprimer les points'; DE: 'Punkte entfernen'; IT: 'Rimuovi punti';
     ES: 'Eliminar puntos'; PT: 'Remover pontos'; AF: 'Verwyder punte'),
    (EN: 'Brightness brush...'; PL: 'Pędzel jasności...'; CS: 'Štětec jasu...';
     FR: 'Pinceau de luminosité…'; DE: 'Helligkeitspinsel...'; IT: 'Pennello luminosità...';
     ES: 'Pincel de brillo...'; PT: 'Pincel de brilho...'; AF: 'Helderheidskwas...'),
    (EN: 'Focus brush...'; PL: 'Pędzel ostrości...'; CS: 'Štětec ostrosti...';
     FR: 'Pinceau de netteté…'; DE: 'Schärfepinsel...'; IT: 'Pennello nitidezza...';
     ES: 'Pincel de nitidez...'; PT: 'Pincel de nitidez...'; AF: 'Skerptekwas...'),
    (EN: 'Saturation brush...'; PL: 'Pędzel nasycenia...'; CS: 'Štětec sytosti...';
     FR: 'Pinceau de saturation…'; DE: 'Sättigungspinsel...'; IT: 'Pennello saturazione...';
     ES: 'Pincel de saturación...'; PT: 'Pincel de saturação...'; AF: 'Versadigingskwas...'),
    (EN: 'Colour replacement brush...'; PL: 'Pędzel zamiany koloru...'; CS: 'Štětec náhrady barvy...';
     FR: 'Pinceau de remplacement de couleur…'; DE: 'Farbersetzungspinsel...'; IT: 'Pennello sostituzione colore...';
     ES: 'Pincel de reemplazo de color...'; PT: 'Pincel de substituição de cor...'; AF: 'Kleurvervangkwas...'),
    (EN: 'Eraser...'; PL: 'Gumka...'; CS: 'Guma...';
     FR: 'Gomme…'; DE: 'Radiergummi...'; IT: 'Gomma...';
     ES: 'Goma...'; PT: 'Borracha...'; AF: 'Uitveër...'),
    (EN: 'Bucket...'; PL: 'Zalewanie...'; CS: 'Kbelík...';
     FR: 'Seau…'; DE: 'Farbeimer...'; IT: 'Secchiello...';
     ES: 'Bote de pintura...'; PT: 'Balde...'; AF: 'Emmer...'),
    (EN: 'Right button picks a colour from the photo'; PL: 'Prawy przycisk pobiera kolor ze zdjęcia'; CS: 'Pravé tlačítko nabere barvu z fotografie';
     FR: 'Le bouton droit prélève une couleur sur la photo'; DE: 'Rechte Taste nimmt eine Farbe aus dem Foto auf'; IT: 'Il pulsante destro preleva un colore dalla foto';
     ES: 'El botón derecho toma un color de la foto'; PT: 'O botão direito recolhe uma cor da fotografia'; AF: 'Regterknoppie neem ’n kleur uit die foto'),
    (EN: 'Protection mask...'; PL: 'Maska ochronna...'; CS: 'Ochranná maska...';
     FR: 'Masque de protection…'; DE: 'Schutzmaske...'; IT: 'Maschera di protezione...';
     ES: 'Máscara de protección...'; PT: 'Máscara de proteção...'; AF: 'Beskermingsmasker...'),
    (EN: 'Paints with the chosen colour'; PL: 'Maluje wybranym kolorem'; CS: 'Maluje zvolenou barvou';
     FR: 'Peint avec la couleur choisie'; DE: 'Malt mit der gewählten Farbe'; IT: 'Dipinge con il colore scelto';
     ES: 'Pinta con el color elegido'; PT: 'Pinta com a cor escolhida'; AF: 'Verf met die gekose kleur'),
    (EN: 'Lightens or darkens the area under the brush'; PL: 'Rozjaśnia albo przyciemnia miejsca pod pędzlem'; CS: 'Zesvětluje nebo ztmavuje místa pod štětcem';
     FR: 'Éclaircit ou assombrit la zone sous le pinceau'; DE: 'Hellt Stellen unter dem Pinsel auf oder dunkelt sie ab'; IT: 'Schiarisce o scurisce le zone sotto il pennello';
     ES: 'Aclara u oscurece las zonas bajo el pincel'; PT: 'Clareia ou escurece as zonas sob o pincel'; AF: 'Maak dele onder die kwas ligter of donkerder'),
    (EN: 'Sharpens or blurs the area under the brush'; PL: 'Wyostrza albo rozmywa miejsca pod pędzlem'; CS: 'Zaostřuje nebo rozostřuje místa pod štětcem';
     FR: 'Accentue ou adoucit la netteté sous le pinceau'; DE: 'Schärft Stellen unter dem Pinsel oder zeichnet sie weich'; IT: 'Rende più nitide o sfoca le zone sotto il pennello';
     ES: 'Enfoca o desenfoca las zonas bajo el pincel'; PT: 'Torna mais nítidas ou desfoca as zonas sob o pincel'; AF: 'Verskerp of verdof dele onder die kwas'),
    (EN: 'Strengthens or weakens colours under the brush'; PL: 'Wzmacnia albo osłabia kolory pod pędzlem'; CS: 'Zesiluje nebo zeslabuje barvy pod štětcem';
     FR: 'Renforce ou atténue les couleurs sous le pinceau'; DE: 'Verstärkt oder verringert die Farben unter dem Pinsel'; IT: 'Rafforza o attenua i colori sotto il pennello';
     ES: 'Refuerza o atenúa los colores bajo el pincel'; PT: 'Reforça ou atenua as cores sob o pincel'; AF: 'Versterk of verswak kleure onder die kwas'),
    (EN: 'Changes one colour into another under the brush'; PL: 'Zamienia pod pędzlem jeden kolor na inny'; CS: 'Nahrazuje pod štětcem jednu barvu jinou';
     FR: 'Remplace une couleur par une autre sous le pinceau'; DE: 'Ersetzt unter dem Pinsel eine Farbe durch eine andere'; IT: 'Sostituisce un colore con un altro sotto il pennello';
     ES: 'Reemplaza un color por otro bajo el pincel'; PT: 'Substitui uma cor por outra sob o pincel'; AF: 'Vervang een kleur met ’n ander onder die kwas'),
    (EN: 'Erases to transparency or restores what was erased'; PL: 'Wymazuje do przezroczystości albo przywraca wymazane miejsca'; CS: 'Maže do průhlednosti nebo obnovuje smazaná místa';
     FR: 'Efface jusqu’à la transparence ou restaure les zones effacées'; DE: 'Radiert bis zur Transparenz oder stellt Radiertes wieder her'; IT: 'Cancella fino alla trasparenza o ripristina le zone cancellate';
     ES: 'Borra hasta la transparencia o restaura las zonas borradas'; PT: 'Apaga até à transparência ou restaura as zonas apagadas'; AF: 'Vee uit tot deursigtigheid of herstel uitgeveede dele'),
    (EN: 'Fills an area similar to the clicked place with colour'; PL: 'Wypełnia kolorem obszar podobny do klikniętego miejsca'; CS: 'Vyplní barvou oblast podobnou místu kliknutí';
     FR: 'Remplit de couleur une zone semblable à l’endroit cliqué'; DE: 'Füllt einen der angeklickten Stelle ähnlichen Bereich mit Farbe'; IT: 'Riempie di colore un’area simile al punto cliccato';
     ES: 'Rellena de color un área similar al punto pulsado'; PT: 'Preenche com cor uma área semelhante ao local clicado'; AF: 'Vul ’n gebied soortgelyk aan die geklikte plek met kleur'),
    (EN: 'Right button picks a colour from the photo, "Choose" opens the palette'; PL: 'Prawy przycisk pobiera kolor ze zdjęcia, „Wybierz” otwiera paletę'; CS: 'Pravé tlačítko nabere barvu z fotografie, „Vybrat“ otevře paletu';
     FR: 'Le bouton droit prélève une couleur sur la photo, « Choisir » ouvre la palette'; DE: 'Rechte Taste nimmt eine Farbe aus dem Foto auf, „Wählen“ öffnet die Palette'; IT: 'Il pulsante destro preleva un colore dalla foto, «Scegli» apre la tavolozza';
     ES: 'El botón derecho toma un color de la foto, «Elegir» abre la paleta'; PT: 'O botão direito recolhe uma cor da fotografia, «Escolher» abre a paleta'; AF: 'Regterknoppie neem ’n kleur uit die foto, "Kies" maak die palet oop'),
    (EN: 'Covered areas stay unchanged when effects are applied'; PL: 'Zakryte miejsca nie zmieniają się przy nakładaniu efektów'; CS: 'Zakrytá místa se při použití efektů nemění';
     FR: 'Les zones couvertes ne changent pas lors de l’application des effets'; DE: 'Abgedeckte Stellen bleiben beim Anwenden von Effekten unverändert'; IT: 'Le zone coperte non cambiano quando si applicano gli effetti';
     ES: 'Las zonas cubiertas no cambian al aplicar efectos'; PT: 'As zonas cobertas não mudam ao aplicar efeitos'; AF: 'Bedekte dele verander nie wanneer effekte toegepas word nie'),
    (EN: 'Undo will also remove "%s" from the macro being recorded.'; PL: 'Cofnięcie usunie także krok „%s” z nagrywanego makra.'; CS: 'Vrácení zpět odstraní také krok „%s“ z nahrávaného makra.';
     FR: 'L’annulation supprimera aussi l’étape « %s » de la macro en cours d’enregistrement.'; DE: 'Rückgängig entfernt auch den Schritt „%s“ aus dem Makro, das gerade aufgenommen wird.'; IT: 'L’annullamento eliminerà anche il passaggio «%s» dalla macro in registrazione.';
     ES: 'Al deshacer también se eliminará el paso «%s» de la macro que se está grabando.'; PT: 'Anular também eliminará o passo «%s» da macro que está a ser gravada.'; AF: 'Ontdoen sal ook die stap "%s" uit die makro verwyder wat opgeneem word.'),
    (EN: 'Built-in looks'; PL: 'Wyglądy z programu'; CS: 'Vzhledy z programu';
     FR: 'Rendus du programme'; DE: 'Looks aus dem Programm'; IT: 'Stili del programma';
     ES: 'Estilos del programa'; PT: 'Estilos do programa'; AF: 'Voorkomste uit die program'),
    (EN: 'Faded print'; PL: 'Wyblakła odbitka'; CS: 'Vybledlá fotografie';
     FR: 'Tirage délavé'; DE: 'Verblichener Abzug'; IT: 'Stampa sbiadita';
     ES: 'Copia descolorida'; PT: 'Impressão desbotada'; AF: 'Verbleikte afdruk'),
    (EN: 'Muted film'; PL: 'Stonowany film'; CS: 'Tlumený film';
     FR: 'Film discret'; DE: 'Gedämpfter Film'; IT: 'Pellicola tenue';
     ES: 'Película apagada'; PT: 'Película suave'; AF: 'Gedempte film'),
    (EN: 'Matte black'; PL: 'Matowa czerń'; CS: 'Matná černá';
     FR: 'Noir mat'; DE: 'Mattes Schwarz'; IT: 'Nero opaco';
     ES: 'Negro mate'; PT: 'Preto mate'; AF: 'Mat swart'),
    (EN: 'Raw silver'; PL: 'Surowe srebro'; CS: 'Syrové stříbro';
     FR: 'Argent brut'; DE: 'Rohes Silber'; IT: 'Argento grezzo';
     ES: 'Plata cruda'; PT: 'Prata crua'; AF: 'Rou silwer'),
    (EN: 'Vivid slide'; PL: 'Barwny slajd'; CS: 'Barevný diapozitiv';
     FR: 'Diapositive vive'; DE: 'Farbkräftiges Dia'; IT: 'Diapositiva vivace';
     ES: 'Diapositiva viva'; PT: 'Diapositivo vivo'; AF: 'Helder skyfie'),
    (EN: 'Warm evening'; PL: 'Ciepły wieczór'; CS: 'Teplý večer';
     FR: 'Soirée chaude'; DE: 'Warmer Abend'; IT: 'Sera calda';
     ES: 'Tarde cálida'; PT: 'Fim de tarde quente'; AF: 'Warm aand'),
    (EN: 'Cool morning'; PL: 'Chłodny poranek'; CS: 'Chladné ráno';
     FR: 'Matin frais'; DE: 'Kühler Morgen'; IT: 'Mattino freddo';
     ES: 'Mañana fría'; PT: 'Manhã fria'; AF: 'Koel oggend'),
    (EN: 'Teal and orange'; PL: 'Turkus i pomarańcz'; CS: 'Tyrkysová a oranžová';
     FR: 'Turquoise et orange'; DE: 'Türkis und Orange'; IT: 'Turchese e arancio';
     ES: 'Turquesa y naranja'; PT: 'Turquesa e laranja'; AF: 'Turkoois en oranje'),
    (EN: 'Golden autumn'; PL: 'Złota jesień'; CS: 'Zlatý podzim';
     FR: 'Automne doré'; DE: 'Goldener Herbst'; IT: 'Autunno dorato';
     ES: 'Otoño dorado'; PT: 'Outono dourado'; AF: 'Goue herfs'),
    (EN: 'Pastels'; PL: 'Pastele'; CS: 'Pastely';
     FR: 'Pastels'; DE: 'Pastelltöne'; IT: 'Pastelli';
     ES: 'Tonos pastel'; PT: 'Tons pastel'; AF: 'Pastelkleure'),
    (EN: 'Die size:'; PL: 'Wielkość kostki:'; CS: 'Velikost kostky:';
     FR: 'Taille du dé :'; DE: 'Würfelgröße:'; IT: 'Dimensione del dado:';
     ES: 'Tamaño del dado:'; PT: 'Tamanho do dado:'; AF: 'Dobbelsteengrootte:'),
    (EN: 'That is a lot of dice to lay out. You can use larger dice or make the picture smaller.'; PL: 'Dużo kostek do ułożenia. Można wybrać większe kostki albo zmniejszyć obraz.'; CS: 'Hodně kostek na skládání. Lze zvolit větší kostky nebo zmenšit obraz.';
     FR: 'Beaucoup de dés à poser. On peut choisir des dés plus grands ou réduire le tableau.'; DE: 'Sehr viele Würfel zum Legen. Größere Würfel oder ein kleineres Bild helfen.'; IT: 'Molti dadi da disporre. Si possono usare dadi più grandi o ridurre il quadro.';
     ES: 'Muchos dados para colocar. Se pueden usar dados más grandes o reducir el cuadro.'; PT: 'Muitos dados para colocar. É possível usar dados maiores ou reduzir o quadro.'; AF: 'Baie dobbelstene om te lê. Groter dobbelstene of ’n kleiner prent sal help.'),
    (EN: 'With so few dice, fine details will be lost. You can use smaller dice or make the picture larger.'; PL: 'Mało kostek, drobne szczegóły znikną. Można wybrać mniejsze kostki albo powiększyć obraz.'; CS: 'Málo kostek, drobné detaily zmizí. Lze zvolit menší kostky nebo zvětšit obraz.';
     FR: 'Peu de dés, les petits détails disparaîtront. On peut choisir des dés plus petits ou agrandir le tableau.'; DE: 'Wenige Würfel, feine Details gehen verloren. Kleinere Würfel oder ein größeres Bild helfen.'; IT: 'Pochi dadi, i dettagli fini spariranno. Si possono usare dadi più piccoli o ingrandire il quadro.';
     ES: 'Pocos dados, los detalles finos desaparecerán. Se pueden usar dados más pequeños o ampliar el cuadro.'; PT: 'Poucos dados, os pormenores finos desaparecerão. É possível usar dados menores ou aumentar o quadro.'; AF: 'Min dobbelstene, fyn besonderhede sal verdwyn. Kleiner dobbelstene of ’n groter prent sal help.'),
    (EN: 'Longer side of the picture (30-200 cm):'; PL: 'Dłuższy bok obrazu (30–200 cm):'; CS: 'Delší strana obrazu (30–200 cm):';
     FR: 'Grand côté du tableau (30–200 cm) :'; DE: 'Längere Bildseite (30–200 cm):'; IT: 'Lato lungo del quadro (30–200 cm):';
     ES: 'Lado largo del cuadro (30–200 cm):'; PT: 'Lado maior do quadro (30–200 cm):'; AF: 'Langer sy van die prent (30–200 cm):'),
    (EN: 'Black out the ones'; PL: 'Zamalowane jedynki'; CS: 'Zamalované jedničky';
     FR: 'Uns peints en noir'; DE: 'Einsen schwarz übermalen'; IT: 'Uno anneriti';
     ES: 'Unos pintados de negro'; PT: 'Uns pintados de preto'; AF: 'Ene swart geverf'),
    (EN: 'Ones to black out: %d'; PL: 'Jedynki do zamalowania: %d'; CS: 'Jedničky k zamalování: %d';
     FR: 'Uns à peindre en noir : %d'; DE: 'Zu übermalende Einsen: %d'; IT: 'Uno da annerire: %d';
     ES: 'Unos para pintar de negro: %d'; PT: 'Uns a pintar de preto: %d'; AF: 'Ene om swart te verf: %d'),
    (EN: 'Dice with the one painted over give true black in the darkest areas'; PL: 'Kostki z zamalowanym jednym oczkiem dają czerń w najciemniejszych miejscach'; CS: 'Kostky se zamalovaným jedním okem dávají v nejtmavších místech černou';
     FR: 'Les dés dont le point du un est peint donnent un vrai noir dans les zones les plus sombres'; DE: 'Würfel mit übermalter Eins ergeben an den dunkelsten Stellen echtes Schwarz'; IT: 'I dadi con il punto dell’uno annerito danno un vero nero nelle zone più scure';
     ES: 'Los dados con el punto del uno pintado dan negro puro en las zonas más oscuras'; PT: 'Os dados com o ponto do um pintado dão preto puro nas zonas mais escuras'; AF: 'Dobbelstene met die een-kolletjie oorgeverf gee ware swart in die donkerste dele'),
    (EN: 'Recorded on a %d × %d px photo'; PL: 'Nagrane na zdjęciu %d × %d px'; CS: 'Nahráno na fotografii %d × %d px';
     FR: 'Enregistrée sur une photo de %d × %d px'; DE: 'Aufgezeichnet an einem Foto mit %d × %d px'; IT: 'Registrata su una foto di %d × %d px';
     ES: 'Grabada en una foto de %d × %d px'; PT: 'Gravada numa fotografia de %d × %d px'; AF: 'Opgeneem op ''n foto van %d × %d px'),
    (EN: 'Overwrite'; PL: 'Nadpisz'; CS: 'Přepsat';
     FR: 'Remplacer'; DE: 'Überschreiben'; IT: 'Sovrascrivi';
     ES: 'Reemplazar'; PT: 'Substituir'; AF: 'Oorskryf'),
    (EN: 'This macro uses an effect that is not available in this version of the program. Please update the program.'; PL: 'To makro używa efektu, którego nie ma w tej wersji programu. Proszę zaktualizować program.'; CS: 'Toto makro používá efekt, který v této verzi programu není. Aktualizujte prosím program.';
     FR: 'Cette macro utilise un effet absent de cette version du programme. Veuillez mettre le programme à jour.'; DE: 'Dieses Makro verwendet einen Effekt, den es in dieser Programmversion nicht gibt. Bitte aktualisieren Sie das Programm.'; IT: 'Questa macro usa un effetto che non è presente in questa versione del programma. Aggiornare il programma.';
     ES: 'Esta macro usa un efecto que no existe en esta versión del programa. Actualice el programa.'; PT: 'Esta macro usa um efeito que não existe nesta versão do programa. Atualize o programa.'; AF: 'Hierdie makro gebruik ''n effek wat nie in hierdie weergawe van die program is nie. Dateer asseblief die program op.'),
    (EN: 'File "%s" was not found. Please locate it.'; PL: 'Nie znaleziono pliku „%s”. Proszę go wskazać.'; CS: 'Soubor „%s“ nebyl nalezen. Vyberte jej prosím.';
     FR: 'Le fichier « %s » est introuvable. Veuillez indiquer son emplacement.'; DE: 'Die Datei „%s“ wurde nicht gefunden. Bitte wählen Sie sie aus.'; IT: 'Il file «%s» non è stato trovato. Indicarne la posizione.';
     ES: 'No se encontró el archivo «%s». Indique dónde está.'; PT: 'O ficheiro «%s» não foi encontrado. Indique a sua localização.'; AF: 'Lêer "%s" is nie gevind nie. Dui asseblief aan waar dit is.'),
    (EN: 'Built-in macros'; PL: 'Makra z programu'; CS: 'Makra z programu';
     FR: 'Macros du programme'; DE: 'Makros aus dem Programm'; IT: 'Macro del programma';
     ES: 'Macros del programa'; PT: 'Macros do programa'; AF: 'Makro''s uit die program'),
    (EN: 'Boost for old smartphone photos'; PL: 'Podbicie starych zdjęć ze smartfona'; CS: 'Vylepšení starých fotek z mobilu';
     FR: 'Amélioration d’anciennes photos de smartphone'; DE: 'Alte Smartphone-Fotos aufbessern'; IT: 'Miglioramento di vecchie foto da smartphone';
     ES: 'Mejora de fotos antiguas de móvil'; PT: 'Melhoria de fotografias antigas de telemóvel'; AF: 'Verbetering van ou slimfoonfoto''s'),
    (EN: 'Brings out detail in the shadows and removes the milky veil from photos taken with an older phone.'; PL: 'Wydobywa szczegóły z cieni i usuwa mleczną poświatę ze zdjęć zrobionych starszym telefonem.'; CS: 'Vytáhne detaily ze stínů a odstraní mléčný závoj z fotografií pořízených starším telefonem.';
     FR: 'Fait ressortir les détails des ombres et supprime le voile laiteux des photos prises avec un ancien téléphone.'; DE: 'Holt Details aus den Schatten und entfernt den milchigen Schleier aus Fotos, die mit einem älteren Handy aufgenommen wurden.'; IT: 'Fa emergere i dettagli nelle ombre e rimuove il velo lattiginoso dalle foto scattate con un vecchio telefono.';
     ES: 'Resalta los detalles de las sombras y elimina el velo lechoso de las fotos hechas con un teléfono antiguo.'; PT: 'Realça os pormenores nas sombras e remove o véu leitoso das fotografias tiradas com um telemóvel antigo.'; AF: 'Bring besonderhede in die skaduwees na vore en verwyder die melkerige waas uit foto''s wat met ''n ouer foon geneem is.'),
    (EN: 'T-shirt print'; PL: 'Nadruk na koszulkę'; CS: 'Potisk trička';
     FR: 'Impression sur t-shirt'; DE: 'T-Shirt-Druck'; IT: 'Stampa su maglietta';
     ES: 'Estampado de camiseta'; PT: 'Estampagem em t-shirt'; AF: 'T-hempdruk'),
    (EN: 'Six ink colours and a fine raster, as in screen printing on fabric.'; PL: 'Sześć kolorów farby i drobny raster, jak w sitodruku na tkaninie.'; CS: 'Šest barev a jemný rastr jako při sítotisku na látku.';
     FR: 'Six couleurs d’encre et une trame fine, comme en sérigraphie sur tissu.'; DE: 'Sechs Druckfarben und ein feines Raster, wie beim Siebdruck auf Stoff.'; IT: 'Sei colori di inchiostro e un retino fine, come nella serigrafia su tessuto.';
     ES: 'Seis colores de tinta y una trama fina, como en la serigrafía sobre tela.'; PT: 'Seis cores de tinta e uma trama fina, como na serigrafia em tecido.'; AF: 'Ses inkkleure en ''n fyn raster, soos by syskermdruk op materiaal.'),
    (EN: 'Refresh an old print'; PL: 'Odświeżenie starej odbitki'; CS: 'Osvěžení staré fotografie';
     FR: 'Rafraîchir un ancien tirage'; DE: 'Alten Abzug auffrischen'; IT: 'Rinnovare una vecchia stampa';
     ES: 'Renovar una copia antigua'; PT: 'Renovar uma impressão antiga'; AF: 'Verfris ''n ou afdruk'),
    (EN: 'Restores the colours and contrast of a faded scan, then gently brings out detail.'; PL: 'Przywraca kolory i kontrast wyblakłego skanu, potem lekko podkreśla szczegóły.'; CS: 'Obnoví barvy a kontrast vybledlého skenu a poté lehce zvýrazní detaily.';
     FR: 'Restitue les couleurs et le contraste d’un scan délavé, puis accentue légèrement les détails.'; DE: 'Stellt Farben und Kontrast eines verblassten Scans wieder her und betont danach leicht die Details.'; IT: 'Ripristina i colori e il contrasto di una scansione sbiadita, poi accentua leggermente i dettagli.';
     ES: 'Recupera los colores y el contraste de un escaneo descolorido y después realza ligeramente los detalles.'; PT: 'Recupera as cores e o contraste de uma digitalização desbotada e depois realça ligeiramente os pormenores.'; AF: 'Herstel die kleure en kontras van ''n verbleikte skandering en beklemtoon dan die besonderhede liggies.'),
    (EN: 'Black and white print'; PL: 'Czarno-biała odbitka'; CS: 'Černobílá fotografie';
     FR: 'Tirage noir et blanc'; DE: 'Schwarz-Weiß-Abzug'; IT: 'Stampa in bianco e nero';
     ES: 'Copia en blanco y negro'; PT: 'Impressão a preto e branco'; AF: 'Swart-en-wit afdruk'),
    (EN: 'Black and white through a yellow filter, with a darker sky and delicate grain.'; PL: 'Czerń i biel przez żółty filtr, z ciemniejszym niebem i delikatnym ziarnem.'; CS: 'Černobílý obraz přes žlutý filtr, s tmavší oblohou a jemným zrnem.';
     FR: 'Noir et blanc à travers un filtre jaune, avec un ciel plus sombre et un grain délicat.'; DE: 'Schwarz-Weiß durch einen Gelbfilter, mit dunklerem Himmel und feinem Korn.'; IT: 'Bianco e nero attraverso un filtro giallo, con un cielo più scuro e una grana delicata.';
     ES: 'Blanco y negro a través de un filtro amarillo, con un cielo más oscuro y un grano delicado.'; PT: 'Preto e branco através de um filtro amarelo, com um céu mais escuro e um grão delicado.'; AF: 'Swart en wit deur ''n geel filter, met ''n donkerder lug en fyn korrel.'),
    (EN: 'Photo from an old album'; PL: 'Zdjęcie ze starego albumu'; CS: 'Fotografie ze starého alba';
     FR: 'Photo d’un vieil album'; DE: 'Foto aus einem alten Album'; IT: 'Foto da un vecchio album';
     ES: 'Foto de un álbum antiguo'; PT: 'Fotografia de um álbum antigo'; AF: 'Foto uit ''n ou album'),
    (EN: 'Warm sepia, grain and darkened corners.'; PL: 'Ciepła sepia, ziarno i przyciemnione rogi.'; CS: 'Teplá sépie, zrno a ztmavené rohy.';
     FR: 'Sépia chaud, grain et coins assombris.'; DE: 'Warmes Sepia, Korn und abgedunkelte Ecken.'; IT: 'Seppia calda, grana e angoli scuriti.';
     ES: 'Sepia cálido, grano y esquinas oscurecidas.'; PT: 'Sépia quente, grão e cantos escurecidos.'; AF: 'Warm sepia, korrel en verdonkerde hoeke.'),
    (EN: 'Landscape without haze'; PL: 'Krajobraz bez mgły'; CS: 'Krajina bez oparu';
     FR: 'Paysage sans brume'; DE: 'Landschaft ohne Dunst'; IT: 'Paesaggio senza foschia';
     ES: 'Paisaje sin neblina'; PT: 'Paisagem sem névoa'; AF: 'Landskap sonder waas'),
    (EN: 'Removes haze in the distance and slightly strengthens the colours.'; PL: 'Usuwa zamglenie w oddali i lekko wzmacnia kolory.'; CS: 'Odstraní opar v dálce a mírně zesílí barvy.';
     FR: 'Supprime la brume au loin et renforce légèrement les couleurs.'; DE: 'Entfernt Dunst in der Ferne und verstärkt leicht die Farben.'; IT: 'Rimuove la foschia in lontananza e rafforza leggermente i colori.';
     ES: 'Elimina la neblina a lo lejos y refuerza ligeramente los colores.'; PT: 'Remove a névoa ao longe e reforça ligeiramente as cores.'; AF: 'Verwyder waas in die verte en versterk die kleure effens.'),
    (EN: 'Holiday slide'; PL: 'Slajd z wakacji'; CS: 'Diapozitiv z dovolené';
     FR: 'Diapositive de vacances'; DE: 'Urlaubsdia'; IT: 'Diapositiva delle vacanze';
     ES: 'Diapositiva de vacaciones'; PT: 'Diapositivo de férias'; AF: 'Vakansieskyfie'),
    (EN: 'The rich colours of a slide with fine grain.'; PL: 'Nasycone kolory slajdu z drobnym ziarnem.'; CS: 'Syté barvy diapozitivu s jemným zrnem.';
     FR: 'Les couleurs saturées d’une diapositive avec un grain fin.'; DE: 'Die satten Farben eines Dias mit feinem Korn.'; IT: 'I colori intensi di una diapositiva con grana fine.';
     ES: 'Los colores intensos de una diapositiva con grano fino.'; PT: 'As cores intensas de um diapositivo com grão fino.'; AF: 'Die ryk kleure van ''n skyfie met fyn korrel.'),
    (EN: 'Photo for the wall'; PL: 'Zdjęcie do powieszenia'; CS: 'Fotografie na stěnu';
     FR: 'Photo à accrocher'; DE: 'Foto für die Wand'; IT: 'Foto da appendere';
     ES: 'Foto para colgar'; PT: 'Fotografia para pendurar'; AF: 'Foto vir die muur'),
    (EN: 'A white margin like a passe-partout, wider at the bottom.'; PL: 'Biały margines jak passe-partout, szerszy na dole.'; CS: 'Bílý okraj jako pasparta, dole širší.';
     FR: 'Marge blanche comme un passe-partout, plus large en bas.'; DE: 'Weißer Rand wie ein Passepartout, unten breiter.'; IT: 'Margine bianco come un passe-partout, più largo in basso.';
     ES: 'Margen blanco como un paspartú, más ancho abajo.'; PT: 'Margem branca como um passe-partout, mais larga em baixo.'; AF: '''n Wit rand soos ''n passepartout, breër aan die onderkant.'),
    (EN: 'This photo has no EXIF data, so the frame was not added.'; PL: 'To zdjęcie nie ma danych EXIF, więc ramka nie została dodana.'; CS: 'Tato fotografie neobsahuje údaje EXIF, proto rámeček nebyl přidán.';
     FR: 'Cette photo ne contient pas de données EXIF, le cadre n’a donc pas été ajouté.'; DE: 'Dieses Foto enthält keine EXIF-Daten, daher wurde der Rahmen nicht hinzugefügt.'; IT: 'Questa foto non contiene dati EXIF, quindi la cornice non è stata aggiunta.';
     ES: 'Esta foto no tiene datos EXIF, por lo que no se ha añadido el marco.'; PT: 'Esta fotografia não tem dados EXIF, por isso a moldura não foi adicionada.'; AF: 'Hierdie foto het geen EXIF-data nie, dus is die raam nie bygevoeg nie.'),
    (EN: 'Photos without the frame (no EXIF data)'; PL: 'Zdjęcia bez ramki (brak danych EXIF)'; CS: 'Fotografie bez rámečku (chybí údaje EXIF)';
     FR: 'Photos sans cadre (pas de données EXIF)'; DE: 'Fotos ohne Rahmen (keine EXIF-Daten)'; IT: 'Foto senza cornice (nessun dato EXIF)';
     ES: 'Fotos sin marco (sin datos EXIF)'; PT: 'Fotografias sem moldura (sem dados EXIF)'; AF: 'Foto''s sonder die raam (geen EXIF-data nie)'),
    (EN: 'The saved macros could not be read. The file has not been changed. Please try again in a moment.'; PL: 'Nie udało się odczytać zapisanych makr. Plik nie został zmieniony. Proszę spróbować ponownie za chwilę.'; CS: 'Uložená makra se nepodařilo načíst. Soubor nebyl změněn. Zkuste to prosím za chvíli znovu.';
     FR: 'Impossible de lire les macros enregistrées. Le fichier n’a pas été modifié. Veuillez réessayer dans un instant.'; DE: 'Die gespeicherten Makros konnten nicht gelesen werden. Die Datei wurde nicht verändert. Bitte versuchen Sie es gleich noch einmal.'; IT: 'Impossibile leggere le macro salvate. Il file non è stato modificato. Riprovare tra qualche istante.';
     ES: 'No se han podido leer las macros guardadas. El archivo no se ha modificado. Inténtelo de nuevo en unos instantes.'; PT: 'Não foi possível ler as macros guardadas. O ficheiro não foi alterado. Tente novamente dentro de momentos.'; AF: 'Die gestoorde makro''s kon nie gelees word nie. Die lêer is nie verander nie. Probeer asseblief oor ''n oomblik weer.'),
    (EN: 'Export all...'; PL: 'Eksportuj wszystkie...'; CS: 'Exportovat vše...';
     FR: 'Tout exporter…'; DE: 'Alle exportieren...'; IT: 'Esporta tutte...';
     ES: 'Exportar todas...'; PT: 'Exportar todas...'; AF: 'Voer alles uit...'),
    (EN: 'Imported macros'; PL: 'Zaimportowane makra'; CS: 'Importovaná makra';
     FR: 'Macros importées'; DE: 'Importierte Makros'; IT: 'Macro importate';
     ES: 'Macros importadas'; PT: 'Macros importadas'; AF: 'Ingevoerde makro''s'),
    (EN: 'Skipped'; PL: 'Pominięte'; CS: 'Přeskočeno';
     FR: 'Ignorées'; DE: 'Übersprungen'; IT: 'Ignorate';
     ES: 'Omitidas'; PT: 'Ignoradas'; AF: 'Oorgeslaan'),
    (EN: 'Skip'; PL: 'Pomiń'; CS: 'Přeskočit';
     FR: 'Ignorer'; DE: 'Überspringen'; IT: 'Ignora';
     ES: 'Omitir'; PT: 'Ignorar'; AF: 'Slaan oor'),
    (EN: 'Keep both'; PL: 'Zachowaj oba'; CS: 'Ponechat obě';
     FR: 'Garder les deux'; DE: 'Beide behalten'; IT: 'Mantieni entrambe';
     ES: 'Conservar ambas'; PT: 'Manter ambas'; AF: 'Behou albei'),
    (EN: 'Some of these macros already exist under the same names. What should be done with them?'; PL: 'Niektóre z tych makr już istnieją pod tymi samymi nazwami. Co z nimi zrobić?'; CS: 'Některá z těchto maker již existují pod stejnými názvy. Co s nimi udělat?';
     FR: 'Certaines de ces macros existent déjà sous le même nom. Que faut-il en faire ?'; DE: 'Einige dieser Makros sind unter demselben Namen bereits vorhanden. Was soll mit ihnen geschehen?'; IT: 'Alcune di queste macro esistono già con lo stesso nome. Che cosa farne?';
     ES: 'Algunas de estas macros ya existen con el mismo nombre. ¿Qué desea hacer con ellas?'; PT: 'Algumas destas macros já existem com o mesmo nome. O que pretende fazer com elas?'; AF: 'Sommige van hierdie makro''s bestaan reeds onder dieselfde name. Wat moet daarmee gedoen word?'),
    (EN: 'History...'; PL: 'Historia...'; CS: 'Historie...';
     FR: 'Historique...'; DE: 'Verlauf...'; IT: 'Cronologia...';
     ES: 'Historial...'; PT: 'Histórico...'; AF: 'Geskiedenis...'),
    (EN: 'History'; PL: 'Historia'; CS: 'Historie';
     FR: 'Historique'; DE: 'Verlauf'; IT: 'Cronologia';
     ES: 'Historial'; PT: 'Histórico'; AF: 'Geskiedenis'),
    (EN: 'Returns to any earlier or undone step'; PL: 'Wraca do dowolnego wcześniejszego albo cofniętego kroku'; CS: 'Vrátí se k libovolnému dřívějšímu nebo vrácenému kroku';
     FR: 'Revient à n’importe quelle étape antérieure ou annulée'; DE: 'Kehrt zu einem beliebigen früheren oder rückgängig gemachten Schritt zurück'; IT: 'Torna a un qualsiasi passaggio precedente o annullato';
     ES: 'Vuelve a cualquier paso anterior o deshecho'; PT: 'Volta a qualquer passo anterior ou anulado'; AF: 'Keer terug na enige vroeëre of ontdane stap'),
    (EN: 'Starting image'; PL: 'Obraz początkowy'; CS: 'Výchozí obrázek';
     FR: 'Image de départ'; DE: 'Ausgangsbild'; IT: 'Immagine iniziale';
     ES: 'Imagen inicial'; PT: 'Imagem inicial'; AF: 'Beginbeeld'),
    (EN: 'Oldest state kept'; PL: 'Najstarszy zachowany stan'; CS: 'Nejstarší zachovaný stav';
     FR: 'État le plus ancien conservé'; DE: 'Ältester erhaltener Zustand'; IT: 'Stato più vecchio conservato';
     ES: 'Estado más antiguo conservado'; PT: 'Estado mais antigo conservado'; AF: 'Oudste bewaarde toestand'),
    (EN: '(undone)'; PL: '(cofnięte)'; CS: '(vráceno zpět)';
     FR: '(annulé)'; DE: '(rückgängig gemacht)'; IT: '(annullato)';
     ES: '(deshecho)'; PT: '(anulado)'; AF: '(ontdaan)'),
    (EN: '(current)'; PL: '(stan obecny)'; CS: '(aktuální stav)';
     FR: '(état actuel)'; DE: '(aktueller Zustand)'; IT: '(stato attuale)';
     ES: '(estado actual)'; PT: '(estado atual)'; AF: '(huidige toestand)'),
    (EN: 'Steps: %d'; PL: 'Kroków: %d'; CS: 'Kroků: %d';
     FR: 'Étapes : %d'; DE: 'Schritte: %d'; IT: 'Passaggi: %d';
     ES: 'Pasos: %d'; PT: 'Passos: %d'; AF: 'Stappe: %d'),
    (EN: 'Steps: %d of %d'; PL: 'Kroków: %d z %d'; CS: 'Kroků: %d z %d';
     FR: 'Étapes : %d sur %d'; DE: 'Schritte: %d von %d'; IT: 'Passaggi: %d di %d';
     ES: 'Pasos: %d de %d'; PT: 'Passos: %d de %d'; AF: 'Stappe: %d van %d'),
    (EN: 'Going back will also remove steps from the macro being recorded. Number of steps: %d.'; PL: 'Powrót usunie także kroki z nagrywanego makra. Liczba kroków: %d.'; CS: 'Návrat odstraní také kroky z nahrávaného makra. Počet kroků: %d.';
     FR: 'Le retour en arrière supprimera aussi des étapes de la macro en cours d’enregistrement. Nombre d’étapes : %d.'; DE: 'Beim Zurückgehen werden auch Schritte aus dem Makro entfernt, das gerade aufgenommen wird. Anzahl der Schritte: %d.'; IT: 'Tornando indietro verranno eliminati anche passaggi dalla macro in registrazione. Numero di passaggi: %d.';
     ES: 'Al volver atrás también se eliminarán pasos de la macro que se está grabando. Número de pasos: %d.'; PT: 'Voltar atrás também eliminará passos da macro que está a ser gravada. Número de passos: %d.'; AF: 'Deur terug te gaan, sal ook stappe uit die makro verwyder word wat opgeneem word. Aantal stappe: %d.'),
    (EN: '(codec from Microsoft Store)'; PL: '(kodek z Microsoft Store)'; CS: '(kodek z Microsoft Store)';
     FR: '(codec du Microsoft Store)'; DE: '(Codec aus dem Microsoft Store)'; IT: '(codec da Microsoft Store)';
     ES: '(códec de Microsoft Store)'; PT: '(codec da Microsoft Store)'; AF: '(kodek uit die Microsoft Store)'),
    (EN: 'Open Microsoft Store'; PL: 'Otwórz Microsoft Store'; CS: 'Otevřít Microsoft Store';
     FR: 'Ouvrir le Microsoft Store'; DE: 'Microsoft Store öffnen'; IT: 'Apri Microsoft Store';
     ES: 'Abrir Microsoft Store'; PT: 'Abrir a Microsoft Store'; AF: 'Maak Microsoft Store oop'),
    (EN: 'The installed codec does not support this file.'; PL: 'Zainstalowany kodek nie obsługuje tego pliku.'; CS: 'Nainstalovaný kodek tento soubor nepodporuje.';
     FR: 'Le codec installé ne prend pas en charge ce fichier.'; DE: 'Der installierte Codec unterstützt diese Datei nicht.'; IT: 'Il codec installato non supporta questo file.';
     ES: 'El códec instalado no admite este archivo.'; PT: 'O codec instalado não suporta este ficheiro.'; AF: 'Die geïnstalleerde kodek ondersteun nie hierdie lêer nie.'),
    (EN: 'Camera'; PL: 'Aparat'; CS: 'Fotoaparát';
     FR: 'Appareil photo'; DE: 'Kamera'; IT: 'Fotocamera';
     ES: 'Cámara'; PT: 'Câmara'; AF: 'Kamera'),
    (EN: 'Lens'; PL: 'Obiektyw'; CS: 'Objektiv';
     FR: 'Objectif'; DE: 'Objektiv'; IT: 'Obiettivo';
     ES: 'Objetivo'; PT: 'Objetiva'; AF: 'Lens'),
    (EN: 'Date taken'; PL: 'Data wykonania'; CS: 'Datum pořízení';
     FR: 'Date de prise de vue'; DE: 'Aufnahmedatum'; IT: 'Data di scatto';
     ES: 'Fecha de captura'; PT: 'Data de captura'; AF: 'Datum geneem'),
    (EN: 'Exposure time'; PL: 'Czas naświetlania'; CS: 'Doba expozice';
     FR: 'Temps de pose'; DE: 'Belichtungszeit'; IT: 'Tempo di esposizione';
     ES: 'Tiempo de exposición'; PT: 'Tempo de exposição'; AF: 'Beligtingstyd'),
    (EN: 'Aperture'; PL: 'Przysłona'; CS: 'Clona';
     FR: 'Ouverture'; DE: 'Blende'; IT: 'Diaframma';
     ES: 'Apertura'; PT: 'Abertura'; AF: 'Diafragma'),
    (EN: 'Sensitivity'; PL: 'Czułość'; CS: 'Citlivost';
     FR: 'Sensibilité'; DE: 'Empfindlichkeit'; IT: 'Sensibilità';
     ES: 'Sensibilidad'; PT: 'Sensibilidade'; AF: 'Sensitiwiteit'),
    (EN: 'Focal length'; PL: 'Ogniskowa'; CS: 'Ohnisková vzdálenost';
     FR: 'Distance focale'; DE: 'Brennweite'; IT: 'Lunghezza focale';
     ES: 'Distancia focal'; PT: 'Distância focal'; AF: 'Brandpuntafstand'),
    (EN: '%s mm (%d mm full-frame equivalent)'; PL: '%s mm (%d mm dla małego obrazka)'; CS: '%s mm (%d mm v přepočtu na kinofilm)';
     FR: '%s mm (%d mm en équivalent 24 × 36)'; DE: '%s mm (%d mm bezogen auf Kleinbild)'; IT: '%s mm (%d mm equivalenti nel formato 35 mm)';
     ES: '%s mm (%d mm equivalentes en formato de 35 mm)'; PT: '%s mm (%d mm equivalentes no formato de 35 mm)'; AF: '%s mm (%d mm volraam-ekwivalent)'),
    (EN: 'Flash'; PL: 'Lampa błyskowa'; CS: 'Blesk';
     FR: 'Flash'; DE: 'Blitz'; IT: 'Flash';
     ES: 'Flash'; PT: 'Flash'; AF: 'Flits'),
    (EN: 'Brightness:'; PL: 'Jasność:'; CS: 'Jas:';
     FR: 'Luminosité :'; DE: 'Helligkeit:'; IT: 'Luminosità:';
     ES: 'Brillo:'; PT: 'Luminosidade:'; AF: 'Helderheid:'),
    (EN: 'Copy text'; PL: 'Kopiuj tekst'; CS: 'Kopírovat text';
     FR: 'Copier le texte'; DE: 'Text kopieren'; IT: 'Copia testo';
     ES: 'Copiar texto'; PT: 'Copiar texto'; AF: 'Kopieer teks'),
    (EN: 'As in the original'; PL: 'Jak w oryginale'; CS: 'Jako v originálu';
     FR: 'Comme l’original'; DE: 'Wie im Original'; IT: 'Come nell''originale';
     ES: 'Como en el original'; PT: 'Como no original'; AF: 'Soos in die oorspronklike'),
    (EN: 'Skipped RAW files (same photo in another format)'; PL: 'Pominięte pliki RAW (to samo zdjęcie w innym formacie)'; CS: 'Přeskočené soubory RAW (stejná fotografie v jiném formátu)';
     FR: 'Fichiers RAW ignorés (même photo dans un autre format)'; DE: 'Übersprungene RAW-Dateien (gleiches Foto in anderem Format)'; IT: 'File RAW ignorati (stessa foto in un altro formato)';
     ES: 'Archivos RAW omitidos (la misma foto en otro formato)'; PT: 'Ficheiros RAW ignorados (a mesma foto noutro formato)'; AF: 'RAW-lêers oorgeslaan (dieselfde foto in ''n ander formaat)'),
    (EN: 'Show on map'; PL: 'Pokaż na mapie'; CS: 'Zobrazit na mapě';
     FR: 'Afficher sur la carte'; DE: 'Auf der Karte anzeigen'; IT: 'Mostra sulla mappa';
     ES: 'Mostrar en el mapa'; PT: 'Mostrar no mapa'; AF: 'Wys op kaart'),
    (EN: 'Opens the place in a browser (OpenStreetMap)'; PL: 'Otwiera to miejsce w przeglądarce (OpenStreetMap)'; CS: 'Otevře místo v prohlížeči (OpenStreetMap)';
     FR: 'Ouvre le lieu dans un navigateur (OpenStreetMap)'; DE: 'Öffnet den Ort im Browser (OpenStreetMap)'; IT: 'Apre il luogo nel browser (OpenStreetMap)';
     ES: 'Abre el lugar en el navegador (OpenStreetMap)'; PT: 'Abre o local no navegador (OpenStreetMap)'; AF: 'Maak die plek in die blaaier oop (OpenStreetMap)'),
    (EN: 'Shooting direction'; PL: 'Kierunek zdjęcia'; CS: 'Směr snímku';
     FR: 'Direction de la prise de vue'; DE: 'Aufnahmerichtung'; IT: 'Direzione di scatto';
     ES: 'Dirección de la toma'; PT: 'Direção da fotografia'; AF: 'Fotorigting'),
    (EN: 'north'; PL: 'północ'; CS: 'sever';
     FR: 'nord'; DE: 'Norden'; IT: 'nord';
     ES: 'norte'; PT: 'norte'; AF: 'noord'),
    (EN: 'north-east'; PL: 'północny wschód'; CS: 'severovýchod';
     FR: 'nord-est'; DE: 'Nordosten'; IT: 'nord-est';
     ES: 'noreste'; PT: 'nordeste'; AF: 'noordoos'),
    (EN: 'east'; PL: 'wschód'; CS: 'východ';
     FR: 'est'; DE: 'Osten'; IT: 'est';
     ES: 'este'; PT: 'este'; AF: 'oos'),
    (EN: 'south-east'; PL: 'południowy wschód'; CS: 'jihovýchod';
     FR: 'sud-est'; DE: 'Südosten'; IT: 'sud-est';
     ES: 'sureste'; PT: 'sudeste'; AF: 'suidoos'),
    (EN: 'south'; PL: 'południe'; CS: 'jih';
     FR: 'sud'; DE: 'Süden'; IT: 'sud';
     ES: 'sur'; PT: 'sul'; AF: 'suid'),
    (EN: 'south-west'; PL: 'południowy zachód'; CS: 'jihozápad';
     FR: 'sud-ouest'; DE: 'Südwesten'; IT: 'sud-ovest';
     ES: 'suroeste'; PT: 'sudoeste'; AF: 'suidwes'),
    (EN: 'west'; PL: 'zachód'; CS: 'západ';
     FR: 'ouest'; DE: 'Westen'; IT: 'ovest';
     ES: 'oeste'; PT: 'oeste'; AF: 'wes'),
    (EN: 'north-west'; PL: 'północny zachód'; CS: 'severozápad';
     FR: 'nord-ouest'; DE: 'Nordwesten'; IT: 'nord-ovest';
     ES: 'noroeste'; PT: 'noroeste'; AF: 'noordwes'),
    (EN: 'Street view'; PL: 'Widok z ulicy'; CS: 'Pohled z ulice';
     FR: 'Vue de la rue'; DE: 'Straßenansicht'; IT: 'Vista dalla strada';
     ES: 'Vista de la calle'; PT: 'Vista da rua'; AF: 'Straataansig'),
    (EN: 'Opens the place at street level in a browser (Google Maps)'; PL: 'Otwiera widok z ulicy w tym miejscu w przeglądarce (Google Maps)'; CS: 'Otevře pohled z ulice v tomto místě v prohlížeči (Google Maps)';
     FR: 'Ouvre la vue de la rue à cet endroit dans un navigateur (Google Maps)'; DE: 'Öffnet die Straßenansicht dieses Ortes im Browser (Google Maps)'; IT: 'Apre la vista dalla strada di questo luogo nel browser (Google Maps)';
     ES: 'Abre la vista de la calle de este lugar en el navegador (Google Maps)'; PT: 'Abre a vista da rua deste local no navegador (Google Maps)'; AF: 'Maak die straataansig van hierdie plek in die blaaier oop (Google Maps)'),
    (EN: 'Street view is not available everywhere.\nIf the screen is black, zoom out with the mouse wheel and choose the nearest street.'; PL: 'Widok z ulicy nie wszędzie jest dostępny.\nGdy ekran jest czarny, wystarczy oddalić widok kółkiem myszy i wybrać najbliższą ulicę.'; CS: 'Pohled z ulice není dostupný všude.\nPokud je obrazovka černá, stačí pohled oddálit kolečkem myši a vybrat nejbližší ulici.';
     FR: 'La vue de la rue n’est pas disponible partout.\nSi l’écran est noir, il suffit de faire un zoom arrière avec la molette de la souris et de choisir la rue la plus proche.'; DE: 'Die Straßenansicht ist nicht überall verfügbar.\nBleibt der Bildschirm schwarz, genügt es, mit dem Mausrad herauszuzoomen und die nächste Straße zu wählen.'; IT: 'La vista dalla strada non è disponibile ovunque.\nSe lo schermo è nero, basta ridurre lo zoom con la rotellina del mouse e scegliere la strada più vicina.';
     ES: 'La vista de la calle no está disponible en todas partes.\nSi la pantalla está negra, basta con alejar la vista con la rueda del ratón y elegir la calle más cercana.'; PT: 'A vista da rua não está disponível em todo o lado.\nSe o ecrã estiver preto, basta afastar a vista com a roda do rato e escolher a rua mais próxima.'; AF: 'Straataansig is nie oral beskikbaar nie.\nAs die skerm swart is, zoem uit met die muiswiel en kies die naaste straat.'),
    (EN: 'Could not open the web browser.'; PL: 'Nie udało się otworzyć przeglądarki.'; CS: 'Webový prohlížeč se nepodařilo otevřít.';
     FR: 'Impossible d’ouvrir le navigateur.'; DE: 'Der Browser konnte nicht geöffnet werden.'; IT: 'Impossibile aprire il browser.';
     ES: 'No se pudo abrir el navegador.'; PT: 'Não foi possível abrir o navegador.'; AF: 'Kon nie die webblaaier oopmaak nie.'),
    (EN: 'Set as wallpaper'; PL: 'Ustaw jako tapetę'; CS: 'Nastavit jako tapetu';
     FR: 'Définir comme fond d’écran'; DE: 'Als Desktophintergrund festlegen'; IT: 'Imposta come sfondo';
     ES: 'Establecer como fondo de escritorio'; PT: 'Definir como fundo do ambiente de trabalho'; AF: 'Stel as muurpapier'),
    (EN: 'Sets the image as the desktop wallpaper'; PL: 'Ustawia obraz jako tapetę pulpitu'; CS: 'Nastaví obrázek jako tapetu plochy';
     FR: 'Définit l’image comme fond d’écran du bureau'; DE: 'Legt das Bild als Desktophintergrund fest'; IT: 'Imposta l''immagine come sfondo del desktop';
     ES: 'Establece la imagen como fondo de escritorio'; PT: 'Define a imagem como fundo do ambiente de trabalho'; AF: 'Stel die beeld as muurpapier vir die lessenaar'),
    (EN: 'Set this image as the desktop wallpaper?'; PL: 'Ustawić ten obraz jako tapetę pulpitu?'; CS: 'Nastavit tento obrázek jako tapetu plochy?';
     FR: 'Définir cette image comme fond d’écran du bureau ?'; DE: 'Dieses Bild als Desktophintergrund festlegen?'; IT: 'Impostare questa immagine come sfondo del desktop?';
     ES: '¿Establecer esta imagen como fondo de escritorio?'; PT: 'Definir esta imagem como fundo do ambiente de trabalho?'; AF: 'Stel hierdie beeld as muurpapier vir die lessenaar?'),
    (EN: 'A copy will be saved in the Pictures folder: %s'; PL: 'Kopia zostanie zapisana w folderze Obrazy: %s'; CS: 'Kopie bude uložena do složky Obrázky: %s';
     FR: 'Une copie sera enregistrée dans le dossier Images : %s'; DE: 'Eine Kopie wird im Ordner „Bilder“ gespeichert: %s'; IT: 'Una copia verrà salvata nella cartella Immagini: %s';
     ES: 'Se guardará una copia en la carpeta Imágenes: %s'; PT: 'Será guardada uma cópia na pasta Imagens: %s'; AF: '''n Kopie sal in die Prente-lêergids gestoor word: %s'),
    (EN: 'Wallpaper set'; PL: 'Ustawiono tapetę'; CS: 'Tapeta nastavena';
     FR: 'Fond d’écran défini'; DE: 'Desktophintergrund festgelegt'; IT: 'Sfondo impostato';
     ES: 'Fondo de escritorio establecido'; PT: 'Fundo do ambiente de trabalho definido'; AF: 'Muurpapier gestel'),
    (EN: 'Could not set the wallpaper.'; PL: 'Nie udało się ustawić tapety.'; CS: 'Tapetu se nepodařilo nastavit.';
     FR: 'Impossible de définir le fond d’écran.'; DE: 'Der Desktophintergrund konnte nicht festgelegt werden.'; IT: 'Impossibile impostare lo sfondo.';
     ES: 'No se pudo establecer el fondo de escritorio.'; PT: 'Não foi possível definir o fundo do ambiente de trabalho.'; AF: 'Kon nie die muurpapier stel nie.'),
    (EN: 'Autochrome'; PL: 'Autochrom'; CS: 'Autochrom';
     FR: 'Autochrome'; DE: 'Autochrom'; IT: 'Autocromia';
     ES: 'Autocromo'; PT: 'Autocromo'; AF: 'Outochroom'),
    (EN: 'Autochrome...'; PL: 'Autochrom...'; CS: 'Autochrom...';
     FR: 'Autochrome...'; DE: 'Autochrom...'; IT: 'Autocromia...';
     ES: 'Autocromo...'; PT: 'Autocromo...'; AF: 'Outochroom...'),
    (EN: 'Colour photo on a glass plate from the early 20th century'; PL: 'Barwne zdjęcie na szklanej płycie z początku XX wieku'; CS: 'Barevná fotografie na skleněné desce z počátku 20. století';
     FR: 'Photo en couleurs sur plaque de verre du début du XXe siècle'; DE: 'Farbfoto auf einer Glasplatte aus dem frühen 20. Jahrhundert'; IT: 'Foto a colori su lastra di vetro dell’inizio del XX secolo';
     ES: 'Foto en color sobre placa de vidrio de principios del siglo XX'; PT: 'Fotografia a cores em chapa de vidro do início do século XX'; AF: 'Kleurfoto op ’n glasplaat uit die vroeë 20ste eeu'),
    (EN: 'Plate condition:'; PL: 'Stan płyty:'; CS: 'Stav desky:';
     FR: 'État de la plaque :'; DE: 'Zustand der Platte:'; IT: 'Stato della lastra:';
     ES: 'Estado de la placa:'; PT: 'Estado da chapa:'; AF: 'Toestand van die plaat:'),
    (EN: 'Well preserved'; PL: 'Dobrze zachowana'; CS: 'Dobře zachovaná';
     FR: 'Bien conservée'; DE: 'Gut erhalten'; IT: 'Ben conservata';
     ES: 'Bien conservada'; PT: 'Bem conservada'; AF: 'Goed bewaar'),
    (EN: 'Pink cast'; PL: 'Zaróżowiona'; CS: 'Narůžovělá';
     FR: 'Dominante rose'; DE: 'Rosastich'; IT: 'Dominante rosa';
     ES: 'Dominante rosada'; PT: 'Dominante rosada'; AF: 'Pienk tint'),
    (EN: 'Greenish cast'; PL: 'Zazieleniona'; CS: 'Nazelenalá';
     FR: 'Dominante verdâtre'; DE: 'Grünstich'; IT: 'Dominante verdastra';
     ES: 'Dominante verdosa'; PT: 'Dominante esverdeada'; AF: 'Groenerige tint'),
    (EN: 'Blue shadows'; PL: 'Niebieskie cienie'; CS: 'Modré stíny';
     FR: 'Ombres bleues'; DE: 'Blaue Schatten'; IT: 'Ombre blu';
     ES: 'Sombras azules'; PT: 'Sombras azuis'; AF: 'Blou skaduwees'),
    (EN: 'JPEG XL files need Windows 11 24H2 or later.'; PL: 'Pliki JPEG XL wymagają systemu Windows 11 24H2 lub nowszego.'; CS: 'Soubory JPEG XL vyžadují systém Windows 11 24H2 nebo novější.';
     FR: 'Les fichiers JPEG XL nécessitent Windows 11 24H2 ou une version ultérieure.'; DE: 'JPEG-XL-Dateien erfordern Windows 11 24H2 oder höher.'; IT: 'I file JPEG XL richiedono Windows 11 24H2 o versioni successive.';
     ES: 'Los archivos JPEG XL requieren Windows 11 24H2 o una versión posterior.'; PT: 'Os ficheiros JPEG XL requerem o Windows 11 24H2 ou posterior.'; AF: 'JPEG XL-lêers vereis Windows 11 24H2 of later.'),
    (EN: 'Hold P to see the photo without this effect'; PL: 'Przytrzymany klawisz P pokazuje zdjęcie bez tego efektu'; CS: 'Podržením klávesy P zobrazíte fotografii bez tohoto efektu';
     FR: 'Maintenez la touche P pour voir la photo sans cet effet'; DE: 'Halten Sie die Taste P gedrückt, um das Foto ohne diesen Effekt zu sehen'; IT: 'Tenere premuto il tasto P per vedere la foto senza questo effetto';
     ES: 'Mantenga pulsada la tecla P para ver la foto sin este efecto'; PT: 'Mantenha premida a tecla P para ver a fotografia sem este efeito'; AF: 'Hou P in om die foto sonder hierdie effek te sien'),
    (EN: 'Cancelled'; PL: 'Przerwano'; CS: 'Přerušeno';
     FR: 'Interrompu'; DE: 'Abgebrochen'; IT: 'Interrotto';
     ES: 'Interrumpido'; PT: 'Interrompido'; AF: 'Gestop'),
    (EN: 'The macro file was damaged. The macros were restored from a backup copy; the most recent changes may be missing.'; PL: 'Plik z makrami był uszkodzony. Makra zostały odtworzone z kopii zapasowej; może brakować ostatnich zmian.'; CS: 'Soubor s makry byl poškozen. Makra byla obnovena ze záložní kopie; poslední změny mohou chybět.';
     FR: 'Le fichier des macros était endommagé. Les macros ont été restaurées à partir d’une copie de sauvegarde ; les dernières modifications peuvent manquer.'; DE: 'Die Makrodatei war beschädigt. Die Makros wurden aus einer Sicherungskopie wiederhergestellt; die letzten Änderungen können fehlen.'; IT: 'Il file delle macro era danneggiato. Le macro sono state ripristinate da una copia di backup; le ultime modifiche potrebbero mancare.';
     ES: 'El archivo de macros estaba dañado. Las macros se han restaurado desde una copia de seguridad; pueden faltar los últimos cambios.'; PT: 'O ficheiro de macros estava danificado. As macros foram restauradas a partir de uma cópia de segurança; podem faltar as últimas alterações.'; AF: 'Die makrolêer was beskadig. Die makro’s is uit ’n rugsteunkopie herstel; die jongste veranderinge kan ontbreek.'),
    (EN: 'The macro file was damaged and some macros could not be read.'; PL: 'Plik z makrami był uszkodzony i części makr nie udało się odczytać.'; CS: 'Soubor s makry byl poškozen a některá makra se nepodařilo načíst.';
     FR: 'Le fichier des macros était endommagé et certaines macros n’ont pas pu être lues.'; DE: 'Die Makrodatei war beschädigt und einige Makros konnten nicht gelesen werden.'; IT: 'Il file delle macro era danneggiato e non è stato possibile leggere alcune macro.';
     ES: 'El archivo de macros estaba dañado y no se han podido leer algunas macros.'; PT: 'O ficheiro de macros estava danificado e não foi possível ler algumas macros.'; AF: 'Die makrolêer was beskadig en sommige makro’s kon nie gelees word nie.'),
    (EN: 'Photos are still being processed. Stop and close the program?'; PL: 'Zdjęcia są jeszcze przetwarzane. Przerwać i zamknąć program?'; CS: 'Fotografie se ještě zpracovávají. Přerušit a zavřít program?';
     FR: 'Les photos sont encore en cours de traitement. Interrompre et fermer le programme ?'; DE: 'Die Fotos werden noch verarbeitet. Abbrechen und das Programm schließen?'; IT: 'Le foto sono ancora in elaborazione. Interrompere e chiudere il programma?';
     ES: 'Las fotos aún se están procesando. ¿Interrumpir y cerrar el programa?'; PT: 'As fotografias ainda estão a ser processadas. Interromper e fechar o programa?'; AF: 'Die foto’s word nog verwerk. Stop en maak die program toe?'),
    (EN: 'The image size is too large. The maximum is %d megapixels.'; PL: 'Rozmiar obrazu jest za duży. Największy możliwy to %d megapikseli.'; CS: 'Rozměr obrázku je příliš velký. Maximum je %d megapixelů.';
     FR: 'La taille de l’image est trop grande. Le maximum est de %d mégapixels.'; DE: 'Die Bildgröße ist zu groß. Maximal möglich sind %d Megapixel.'; IT: 'Le dimensioni dell’immagine sono eccessive. Il massimo è di %d megapixel.';
     ES: 'El tamaño de la imagen es demasiado grande. El máximo es de %d megapíxeles.'; PT: 'O tamanho da imagem é demasiado grande. O máximo é de %d megapíxeis.'; AF: 'Die beeldgrootte is te groot. Die maksimum is %d megapieksels.'),
    (EN: 'No red pupil found. Select only the pupil, as tightly as possible.'; PL: 'Nie znaleziono czerwonej źrenicy. Należy zaznaczyć samą źrenicę, możliwie najciaśniej.'; CS: 'Červená zornice nebyla nalezena. Vyberte jen samotnou zornici, co nejtěsněji.';
     FR: 'Aucune pupille rouge trouvée. Sélectionnez la pupille seule, au plus près.'; DE: 'Keine rote Pupille gefunden. Wählen Sie nur die Pupille aus, möglichst eng.'; IT: 'Nessuna pupilla rossa trovata. Seleziona solo la pupilla, il più strettamente possibile.';
     ES: 'No se ha encontrado ninguna pupila roja. Selecciona solo la pupila, lo más ajustada posible.'; PT: 'Não foi encontrada nenhuma pupila vermelha. Selecione apenas a pupila, o mais justo possível.'; AF: 'Geen rooi pupil gevind nie. Kies net die pupil, so nou as moontlik.'),
    (EN: 'The file "%s" is in %s format. Change its extension to %s?'; PL: 'Plik „%s” jest w formacie %s. Zmienić rozszerzenie na %s?'; CS: 'Soubor „%s“ je ve formátu %s. Změnit příponu na %s?';
     FR: 'Le fichier « %s » est au format %s. Changer son extension en %s ?'; DE: 'Die Datei „%s“ hat das Format %s. Dateiendung in %s ändern?'; IT: 'Il file «%s» è in formato %s. Cambiare l''estensione in %s?';
     ES: 'El archivo «%s» está en formato %s. ¿Cambiar la extensión a %s?'; PT: 'O ficheiro «%s» está no formato %s. Alterar a extensão para %s?'; AF: 'Die lêer "%s" is in %s-formaat. Verander die uitbreiding na %s?'),
    (EN: 'Do not ask again'; PL: 'Nie pytaj więcej'; CS: 'Příště se neptat';
     FR: 'Ne plus demander'; DE: 'Nicht mehr fragen'; IT: 'Non chiedere più';
     ES: 'No volver a preguntar'; PT: 'Não perguntar novamente'; AF: 'Moenie weer vra nie'),
    (EN: 'The file extension could not be changed: %s'; PL: 'Nie udało się zmienić rozszerzenia pliku: %s'; CS: 'Příponu souboru se nepodařilo změnit: %s';
     FR: 'Impossible de modifier l’extension du fichier : %s'; DE: 'Die Dateiendung konnte nicht geändert werden: %s'; IT: 'Impossibile cambiare l''estensione del file: %s';
     ES: 'No se ha podido cambiar la extensión del archivo: %s'; PT: 'Não foi possível alterar a extensão do ficheiro: %s'; AF: 'Die lêeruitbreiding kon nie verander word nie: %s'),
    (EN: 'Ask about changing a wrong file extension'; PL: 'Pytaj o zmianę błędnego rozszerzenia pliku'; CS: 'Ptát se na změnu nesprávné přípony souboru';
     FR: 'Proposer de corriger une extension de fichier erronée'; DE: 'Bei falscher Dateiendung nach Änderung fragen'; IT: 'Chiedi se cambiare un''estensione di file errata';
     ES: 'Preguntar si se cambia una extensión de archivo incorrecta'; PT: 'Perguntar se deve alterar uma extensão de ficheiro errada'; AF: 'Vra of ''n verkeerde lêeruitbreiding verander moet word'),
    (EN: 'Protect bright sky'; PL: 'Chroń jasne niebo'; CS: 'Chránit světlou oblohu';
     FR: 'Protéger le ciel clair'; DE: 'Hellen Himmel schützen'; IT: 'Proteggi il cielo chiaro';
     ES: 'Proteger el cielo claro'; PT: 'Proteger o céu claro'; AF: 'Beskerm helder lug'),
    (EN: 'Select this if a bright sky turns dark after haze removal'; PL: 'Zaznacz, gdy jasne niebo ciemnieje po usunięciu mgły'; CS: 'Zaškrtněte, pokud světlá obloha po odstranění oparu ztmavne';
     FR: 'À cocher si un ciel clair s’assombrit après la suppression du voile'; DE: 'Aktivieren, wenn ein heller Himmel nach dem Entfernen von Dunst dunkel wird'; IT: 'Da selezionare se un cielo chiaro si scurisce dopo la rimozione della foschia';
     ES: 'Marcar si un cielo claro se oscurece tras eliminar la neblina'; PT: 'Selecionar se um céu claro escurecer após a remoção da névoa'; AF: 'Merk dit as ''n helder lug donker word nadat waas verwyder is'),
    (EN: 'Photo print...'; PL: 'Odbitka...'; CS: 'Fotografie na papíře...';
     FR: 'Tirage papier...'; DE: 'Papierabzug...'; IT: 'Stampa su carta...';
     ES: 'Copia en papel...'; PT: 'Cópia em papel...'; AF: 'Foto-afdruk...'),
    (EN: 'Photo print'; PL: 'Odbitka'; CS: 'Fotografie na papíře';
     FR: 'Tirage papier'; DE: 'Papierabzug'; IT: 'Stampa su carta';
     ES: 'Copia en papel'; PT: 'Cópia em papel'; AF: 'Foto-afdruk'),
    (EN: 'Print from the old days: size, paper and a straight or deckled edge'; PL: 'Odbitka jak dawniej: format, papier i brzeg prosty albo ząbkowany'; CS: 'Fotografie jako za starých časů: formát, papír a rovný nebo zoubkovaný okraj';
     FR: 'Tirage à l’ancienne : format, papier et bord droit ou dentelé'; DE: 'Abzug wie früher: Format, Papier und gerader Rand oder Büttenrand'; IT: 'Stampa come una volta: formato, carta e bordo dritto o dentellato';
     ES: 'Copia como las de antes: formato, papel y borde recto o dentado'; PT: 'Cópia como antigamente: formato, papel e rebordo liso ou recortado'; AF: 'Afdruk soos in die ou dae: formaat, papier en ’n reguit of getande rand'),
    (EN: 'Paper'; PL: 'Papier'; CS: 'Papír';
     FR: 'Papier'; DE: 'Papier'; IT: 'Carta';
     ES: 'Papel'; PT: 'Papel'; AF: 'Papier'),
    (EN: 'Smooth semi-matte'; PL: 'Gładki półmatowy'; CS: 'Hladký polomatný';
     FR: 'Lisse semi-mat'; DE: 'Glatt, halbmatt'; IT: 'Liscia semiopaca';
     ES: 'Liso semimate'; PT: 'Liso semimate'; AF: 'Glad, halfmat'),
    (EN: 'Heavy textured'; PL: 'Twardy z fakturą'; CS: 'Tvrdý se strukturou';
     FR: 'Cartonné à grain'; DE: 'Fest, strukturiert'; IT: 'Pesante goffrata';
     ES: 'Grueso con textura'; PT: 'Grosso com textura'; AF: 'Swaar, met tekstuur'),
    (EN: 'Edge'; PL: 'Brzeg'; CS: 'Okraj';
     FR: 'Bord'; DE: 'Rand'; IT: 'Bordo';
     ES: 'Borde'; PT: 'Rebordo'; AF: 'Rand'),
    (EN: 'Straight'; PL: 'Prosty'; CS: 'Rovný';
     FR: 'Droit'; DE: 'Gerade'; IT: 'Dritto';
     ES: 'Recto'; PT: 'Liso'; AF: 'Reguit'),
    (EN: 'Deckled'; PL: 'Ząbkowany'; CS: 'Zoubkovaný';
     FR: 'Dentelé'; DE: 'Büttenrand'; IT: 'Dentellato';
     ES: 'Dentado'; PT: 'Recortado'; AF: 'Getand'),
    (EN: 'Cut again'; PL: 'Utnij jeszcze raz'; CS: 'Oříznout znovu';
     FR: 'Recouper'; DE: 'Neu schneiden'; IT: 'Taglia di nuovo';
     ES: 'Cortar otra vez'; PT: 'Cortar de novo'; AF: 'Sny weer'),
    (EN: 'Finger over the lens (experimental)...'; PL: 'Palec na obiektywie (eksperymentalne)...'; CS: 'Prst na objektivu (experimentální)...';
     FR: 'Doigt sur l''objectif (expérimental)…'; DE: 'Finger vor dem Objektiv (experimentell)...'; IT: 'Dito sull''obiettivo (sperimentale)...';
     ES: 'Dedo en el objetivo (experimental)...'; PT: 'Dedo na objetiva (experimental)...'; AF: 'Vinger voor die lens (eksperimenteel)...'),
    (EN: 'Finger over the lens'; PL: 'Palec na obiektywie'; CS: 'Prst na objektivu';
     FR: 'Doigt sur l''objectif'; DE: 'Finger vor dem Objektiv'; IT: 'Dito sull''obiettivo';
     ES: 'Dedo en el objetivo'; PT: 'Dedo na objetiva'; AF: 'Vinger voor die lens'),
    (EN: 'Recovers the photo from under the blurred edge of a finger'; PL: 'Odzyskuje zdjęcie spod nieostrego brzegu palca'; CS: 'Obnoví fotografii pod neostrým okrajem prstu';
     FR: 'Récupère la photo sous le bord flou d''un doigt'; DE: 'Holt das Foto unter dem unscharfen Rand eines Fingers zurück'; IT: 'Recupera la foto sotto il bordo sfocato di un dito';
     ES: 'Recupera la foto bajo el borde borroso de un dedo'; PT: 'Recupera a fotografia sob a margem desfocada de um dedo'; AF: 'Herwin die foto onder die dowwe rand van ’n vinger'),
    (EN: 'Finger'; PL: 'Palec'; CS: 'Prst';
     FR: 'Doigt'; DE: 'Finger'; IT: 'Dito';
     ES: 'Dedo'; PT: 'Dedo'; AF: 'Vinger'),
    (EN: 'Boundary line'; PL: 'Linia graniczna'; CS: 'Hraniční čára';
     FR: 'Ligne de limite'; DE: 'Grenzlinie'; IT: 'Linea di confine';
     ES: 'Línea límite'; PT: 'Linha limite'; AF: 'Grenslyn'),
    (EN: 'Click the finger in the preview.'; PL: 'Kliknij palec na podglądzie.'; CS: 'Klikněte na prst v náhledu.';
     FR: 'Cliquez sur le doigt dans l''aperçu.'; DE: 'Klicken Sie in der Vorschau auf den Finger.'; IT: 'Fare clic sul dito nell''anteprima.';
     ES: 'Haga clic en el dedo en la vista previa.'; PT: 'Clique no dedo na pré-visualização.'; AF: 'Klik op die vinger in die voorskou.'),
    (EN: 'Click a few points along the edge of the finger. Drag a point to move it, right-click it to remove it. The dotted ends of the line are added automatically. Move the pointer off the photo to see the result.'; PL: 'Kliknij kilka punktów wzdłuż brzegu palca. Punkt można przeciągnąć myszą, a prawym przyciskiem usunąć. Kropkowane końce linii dorysowują się same. Aby zobaczyć wynik, zjedź kursorem ze zdjęcia.'; CS: 'Klikněte na několik bodů podél okraje prstu. Bod lze přetáhnout myší a pravým tlačítkem odstranit. Tečkované konce čáry se doplní samy. Výsledek uvidíte, když sjedete kurzorem z fotografie.';
     FR: 'Cliquez sur quelques points le long du bord du doigt. Faites glisser un point pour le déplacer, cliquez dessus avec le bouton droit pour le supprimer. Les extrémités en pointillé sont ajoutées automatiquement. Sortez le pointeur de la photo pour voir le résultat.'; DE: 'Klicken Sie einige Punkte entlang des Fingerrands an. Ein Punkt lässt sich mit der Maus verschieben und mit der rechten Taste entfernen. Die gepunkteten Enden der Linie werden automatisch ergänzt. Bewegen Sie den Mauszeiger aus dem Foto, um das Ergebnis zu sehen.'; IT: 'Fare clic su alcuni punti lungo il bordo del dito. Trascinare un punto per spostarlo, fare clic con il pulsante destro per rimuoverlo. Le estremità punteggiate della linea vengono aggiunte automaticamente. Spostare il puntatore fuori dalla foto per vedere il risultato.';
     ES: 'Haga clic en varios puntos a lo largo del borde del dedo. Arrastre un punto para moverlo o haga clic en él con el botón derecho para eliminarlo. Los extremos punteados de la línea se añaden automáticamente. Saque el puntero de la foto para ver el resultado.'; PT: 'Clique em alguns pontos ao longo da margem do dedo. Arraste um ponto para o mover ou clique nele com o botão direito para o remover. As extremidades ponteadas da linha são acrescentadas automaticamente. Retire o ponteiro da fotografia para ver o resultado.'; AF: 'Klik ’n paar punte langs die rand van die vinger. Sleep ’n punt om dit te skuif, regskliek daarop om dit te verwyder. Die gestippelde ente van die lyn word outomaties bygevoeg. Skuif die wyser van die foto af om die resultaat te sien.'),
    (EN: 'No finger found here. Click the middle of a finger that touches the edge of the photo.'; PL: 'Tu nie widać palca. Kliknij środek palca, który dotyka krawędzi zdjęcia.'; CS: 'Tady prst není vidět. Klikněte na střed prstu, který se dotýká okraje fotografie.';
     FR: 'Aucun doigt trouvé ici. Cliquez au milieu d''un doigt qui touche le bord de la photo.'; DE: 'Hier wurde kein Finger gefunden. Klicken Sie in die Mitte eines Fingers, der den Bildrand berührt.'; IT: 'Qui non è stato trovato alcun dito. Fare clic al centro di un dito che tocca il bordo della foto.';
     ES: 'Aquí no se ha encontrado ningún dedo. Haga clic en el centro de un dedo que toque el borde de la foto.'; PT: 'Não foi encontrado nenhum dedo aqui. Clique no centro de um dedo que toque na margem da fotografia.'; AF: 'Geen vinger hier gevind nie. Klik in die middel van ’n vinger wat aan die rand van die foto raak.'),
    (EN: 'Edge recovery:'; PL: 'Odzyskiwanie brzegu:'; CS: 'Obnova okraje:';
     FR: 'Récupération du bord :'; DE: 'Rand wiederherstellen:'; IT: 'Recupero del bordo:';
     ES: 'Recuperación del borde:'; PT: 'Recuperação da margem:'; AF: 'Randherwinning:'),
    (EN: 'Darkening of the covered part:'; PL: 'Przyciemnienie zasłoniętej części:'; CS: 'Ztmavení zakryté části:';
     FR: 'Assombrissement de la partie cachée :'; DE: 'Verdeckten Teil abdunkeln:'; IT: 'Scurimento della parte coperta:';
     ES: 'Oscurecimiento de la parte cubierta:'; PT: 'Escurecimento da parte coberta:'; AF: 'Verdonkering van die bedekte deel:'),
    (EN: 'Fill with surrounding texture'; PL: 'Wypełnienie fakturą otoczenia'; CS: 'Vyplnit strukturou okolí';
     FR: 'Remplir avec la texture environnante'; DE: 'Mit umgebender Struktur füllen'; IT: 'Riempi con la trama circostante';
     ES: 'Rellenar con la textura del entorno'; PT: 'Preencher com a textura circundante'; AF: 'Vul met omliggende tekstuur'),
    (EN: 'Texture source'; PL: 'Źródło faktury'; CS: 'Zdroj struktury';
     FR: 'Source de la texture'; DE: 'Quelle der Struktur'; IT: 'Origine della trama';
     ES: 'Origen de la textura'; PT: 'Origem da textura'; AF: 'Tekstuurbron'),
    (EN: 'Click the place to take the texture from. Its outline is shown in the preview.'; PL: 'Kliknij miejsce, z którego ma być wzięta faktura. Jego obrys widać na podglądzie.'; CS: 'Klikněte na místo, ze kterého se má struktura převzít. Jeho obrys je vidět v náhledu.';
     FR: 'Cliquez à l''endroit où prendre la texture. Son contour est visible dans l''aperçu.'; DE: 'Klicken Sie auf die Stelle, von der die Struktur genommen werden soll. Ihr Umriss ist in der Vorschau sichtbar.'; IT: 'Fare clic sul punto da cui prendere la trama. Il contorno è visibile nell''anteprima.';
     ES: 'Haga clic en el lugar del que se tomará la textura. Su contorno se ve en la vista previa.'; PT: 'Clique no local de onde retirar a textura. O contorno é visível na pré-visualização.'; AF: 'Klik op die plek waarvandaan die tekstuur geneem moet word. Die omtrek is in die voorskou sigbaar.'),
    (EN: 'No texture can be taken here. Click a larger uniform area away from the finger.'; PL: 'Stąd nie da się wziąć faktury. Kliknij większe jednolite miejsce z dala od palca.'; CS: 'Odtud nelze strukturu převzít. Klikněte na větší jednolité místo dál od prstu.';
     FR: 'Impossible de prendre une texture ici. Cliquez sur une zone uniforme plus grande, loin du doigt.'; DE: 'Von hier kann keine Struktur genommen werden. Klicken Sie auf eine größere gleichmäßige Fläche abseits des Fingers.'; IT: 'Da qui non si può prendere una trama. Fare clic su una zona uniforme più grande, lontano dal dito.';
     ES: 'De aquí no se puede tomar la textura. Haga clic en una zona uniforme más grande, lejos del dedo.'; PT: 'Não é possível retirar a textura daqui. Clique numa zona uniforme maior, longe do dedo.'; AF: 'Geen tekstuur kan hier geneem word nie. Klik op ’n groter egalige area weg van die vinger.'),
    (EN: 'No uniform area next to the finger. Click the place to take the texture from.'; PL: 'Obok palca nie ma jednolitego miejsca. Kliknij miejsce, z którego ma być wzięta faktura.'; CS: 'Vedle prstu není jednolité místo. Klikněte na místo, ze kterého se má struktura převzít.';
     FR: 'Aucune zone uniforme à côté du doigt. Cliquez à l''endroit où prendre la texture.'; DE: 'Neben dem Finger gibt es keine gleichmäßige Fläche. Klicken Sie auf die Stelle, von der die Struktur genommen werden soll.'; IT: 'Accanto al dito non c’è una zona uniforme. Fare clic sul punto da cui prendere la trama.';
     ES: 'Junto al dedo no hay una zona uniforme. Haga clic en el lugar del que se tomará la textura.'; PT: 'Não há uma zona uniforme junto ao dedo. Clique no local de onde retirar a textura.'; AF: 'Daar is geen egalige area langs die vinger nie. Klik op die plek waarvandaan die tekstuur geneem moet word.'),
    (EN: 'Crop off the covered part'; PL: 'Przytnij zasłoniętą część'; CS: 'Oříznout zakrytou část';
     FR: 'Rogner la partie cachée'; DE: 'Verdeckten Teil abschneiden'; IT: 'Ritaglia la parte coperta';
     ES: 'Recortar la parte cubierta'; PT: 'Recortar a parte coberta'; AF: 'Sny die bedekte deel af'),
    (EN: 'Drag the line in the preview to set where the photo is cut.'; PL: 'Przeciągnij linię na podglądzie, aby ustawić miejsce cięcia.'; CS: 'Přetažením čáry v náhledu nastavíte místo řezu.';
     FR: 'Faites glisser la ligne dans l''aperçu pour choisir où couper la photo.'; DE: 'Ziehen Sie die Linie in der Vorschau an die Stelle, an der das Foto beschnitten wird.'; IT: 'Trascinare la linea nell''anteprima per scegliere dove tagliare la foto.';
     ES: 'Arrastre la línea en la vista previa para elegir por dónde cortar la foto.'; PT: 'Arraste a linha na pré-visualização para definir onde cortar a fotografia.'; AF: 'Sleep die lyn in die voorskou om te kies waar die foto gesny word.'),
    (EN: 'Date only'; PL: 'Tylko data'; CS: 'Pouze datum';
     FR: 'Date uniquement'; DE: 'Nur Datum'; IT: 'Solo la data';
     ES: 'Solo la fecha'; PT: 'Apenas a data'; AF: 'Slegs datum'),
    (EN: 'No date found in the painted area.'; PL: 'W zamalowanym miejscu nie znaleziono daty.'; CS: 'V zamalované oblasti nebylo nalezeno datum.';
     FR: 'Aucune date trouvée dans la zone peinte.'; DE: 'Im übermalten Bereich wurde kein Datum gefunden.'; IT: 'Nessuna data trovata nell’area dipinta.';
     ES: 'No se encontró ninguna fecha en el área pintada.'; PT: 'Nenhuma data encontrada na área pintada.'; AF: 'Geen datum in die geverfde area gevind nie.'),
    (EN: 'Embedded video'; PL: 'Film w zdjęciu'; CS: 'Video ve fotografii';
     FR: 'Vidéo dans la photo'; DE: 'Video im Foto'; IT: 'Video nella foto';
     ES: 'Vídeo en la foto'; PT: 'Vídeo na fotografia'; AF: 'Video in die foto'),
    (EN: 'HDR gain map'; PL: 'Mapa HDR'; CS: 'Mapa HDR';
     FR: 'Carte de gain HDR'; DE: 'HDR-Gain-Map'; IT: 'Mappa di guadagno HDR';
     ES: 'Mapa de ganancia HDR'; PT: 'Mapa de ganho HDR'; AF: 'HDR-kaart'),
    (EN: 'lost on saving'; PL: 'ginie przy zapisie'; CS: 'při uložení se ztratí';
     FR: 'disparaît à l''enregistrement'; DE: 'geht beim Speichern verloren'; IT: 'si perde al salvataggio';
     ES: 'se pierde al guardar'; PT: 'perde-se ao guardar'; AF: 'gaan verlore by stoor'),
    (EN: 'Origin'; PL: 'Pochodzenie'; CS: 'Původ';
     FR: 'Origine'; DE: 'Herkunft'; IT: 'Origine';
     ES: 'Origen'; PT: 'Origem'; AF: 'Oorsprong'),
    (EN: 'not verified'; PL: 'niezweryfikowane'; CS: 'neověřeno';
     FR: 'non vérifié'; DE: 'nicht überprüft'; IT: 'non verificato';
     ES: 'sin verificar'; PT: 'não verificado'; AF: 'nie geverifieer nie'),
    (EN: 'AI-generated'; PL: 'wygenerowane przez AI'; CS: 'vytvořeno pomocí AI';
     FR: 'généré par IA'; DE: 'KI-generiert'; IT: 'generato con IA';
     ES: 'generado con IA'; PT: 'gerado por IA'; AF: 'deur KI gegenereer'),
    (EN: 'partly AI-generated'; PL: 'częściowo wygenerowane przez AI'; CS: 'částečně vytvořeno pomocí AI';
     FR: 'partiellement généré par IA'; DE: 'teilweise KI-generiert'; IT: 'parzialmente generato con IA';
     ES: 'generado parcialmente con IA'; PT: 'parcialmente gerado por IA'; AF: 'gedeeltelik deur KI gegenereer'),
    (EN: 'Recovery from damaged files...'; PL: 'Odzyskiwanie z uszkodzonych plików...'; CS: 'Obnova z poškozených souborů...';
     FR: 'Récupération depuis des fichiers endommagés…'; DE: 'Wiederherstellung aus beschädigten Dateien...'; IT: 'Recupero da file danneggiati...';
     ES: 'Recuperación de archivos dañados...'; PT: 'Recuperação de ficheiros danificados...'; AF: 'Herwinning uit beskadigde lêers...'),
    (EN: 'Recovery from damaged files'; PL: 'Odzyskiwanie z uszkodzonych plików'; CS: 'Obnova z poškozených souborů';
     FR: 'Récupération depuis des fichiers endommagés'; DE: 'Wiederherstellung aus beschädigten Dateien'; IT: 'Recupero da file danneggiati';
     ES: 'Recuperación de archivos dañados'; PT: 'Recuperação de ficheiros danificados'; AF: 'Herwinning uit beskadigde lêers'),
    (EN: 'Finds what is left of a photo in a damaged file'; PL: 'Znajduje to, co zostało ze zdjęcia w uszkodzonym pliku'; CS: 'Najde, co zbylo z fotografie v poškozeném souboru';
     FR: 'Trouve ce qui reste d’une photo dans un fichier endommagé'; DE: 'Findet, was von einem Foto in einer beschädigten Datei übrig ist'; IT: 'Trova ciò che resta di una foto in un file danneggiato';
     ES: 'Encuentra lo que queda de una foto en un archivo dañado'; PT: 'Encontra o que resta de uma fotografia num ficheiro danificado'; AF: 'Vind wat van ’n foto in ’n beskadigde lêer oorbly'),
    (EN: 'Choose file...'; PL: 'Wybierz plik...'; CS: 'Vybrat soubor...';
     FR: 'Choisir un fichier…'; DE: 'Datei wählen...'; IT: 'Scegli file...';
     ES: 'Elegir archivo...'; PT: 'Escolher ficheiro...'; AF: 'Kies lêer...'),
    (EN: 'Choose folder...'; PL: 'Wybierz folder...'; CS: 'Vybrat složku...';
     FR: 'Choisir un dossier…'; DE: 'Ordner wählen...'; IT: 'Scegli cartella...';
     ES: 'Elegir carpeta...'; PT: 'Escolher pasta...'; AF: 'Kies vouer...'),
    (EN: 'Save...'; PL: 'Zapisz...'; CS: 'Uložit...';
     FR: 'Enregistrer…'; DE: 'Speichern...'; IT: 'Salva...';
     ES: 'Guardar...'; PT: 'Guardar...'; AF: 'Stoor...'),
    (EN: 'Open in the program'; PL: 'Otwórz w programie'; CS: 'Otevřít v programu';
     FR: 'Ouvrir dans le programme'; DE: 'Im Programm öffnen'; IT: 'Apri nel programma';
     ES: 'Abrir en el programa'; PT: 'Abrir no programa'; AF: 'Maak in die program oop'),
    (EN: 'Found:'; PL: 'Znalezione:'; CS: 'Nalezeno:';
     FR: 'Trouvé :'; DE: 'Gefunden:'; IT: 'Trovati:';
     ES: 'Encontrado:'; PT: 'Encontrado:'; AF: 'Gevind:'),
    (EN: 'Smaller photo'; PL: 'Mniejsze zdjęcie'; CS: 'Menší fotografie';
     FR: 'Photo plus petite'; DE: 'Kleineres Foto'; IT: 'Foto più piccola';
     ES: 'Foto más pequeña'; PT: 'Fotografia mais pequena'; AF: 'Kleiner foto'),
    (EN: 'Album cover'; PL: 'Okładka płyty'; CS: 'Obal alba';
     FR: 'Pochette d’album'; DE: 'Albumcover'; IT: 'Copertina di un album';
     ES: 'Carátula de un álbum'; PT: 'Capa de um álbum'; AF: 'Albumomslag'),
    (EN: 'Other image'; PL: 'Inny obraz'; CS: 'Jiný obrázek';
     FR: 'Autre image'; DE: 'Anderes Bild'; IT: 'Altra immagine';
     ES: 'Otra imagen'; PT: 'Outra imagem'; AF: 'Ander beeld'),
    (EN: 'nothing found'; PL: 'nic nie znaleziono'; CS: 'nic nenalezeno';
     FR: 'rien trouvé'; DE: 'nichts gefunden'; IT: 'nessun risultato';
     ES: 'no se encontró nada'; PT: 'nada encontrado'; AF: 'niks gevind nie'),
    (EN: 'not saved'; PL: 'nie zapisano'; CS: 'neuloženo';
     FR: 'non enregistré'; DE: 'nicht gespeichert'; IT: 'non salvata';
     ES: 'no guardada'; PT: 'não guardada'; AF: 'nie gestoor nie'),
    (EN: 'recovered'; PL: 'odzyskane'; CS: 'obnoveno';
     FR: 'récupéré'; DE: 'wiederhergestellt'; IT: 'recuperato';
     ES: 'recuperado'; PT: 'recuperado'; AF: 'herwin'),
    (EN: 'This file is not damaged.'; PL: 'Ten plik nie jest uszkodzony.'; CS: 'Tento soubor není poškozený.';
     FR: 'Ce fichier n’est pas endommagé.'; DE: 'Diese Datei ist nicht beschädigt.'; IT: 'Questo file non è danneggiato.';
     ES: 'Este archivo no está dañado.'; PT: 'Este ficheiro não está danificado.'; AF: 'Hierdie lêer is nie beskadig nie.'),
    (EN: 'The photo is damaged, only part of it has survived.'; PL: 'Zdjęcie jest uszkodzone, ocalała tylko część.'; CS: 'Fotografie je poškozená, zachovala se jen část.';
     FR: 'La photo est endommagée, seule une partie a été préservée.'; DE: 'Das Foto ist beschädigt, nur ein Teil ist erhalten.'; IT: 'La foto è danneggiata, se ne è salvata solo una parte.';
     ES: 'La foto está dañada, solo se conserva una parte.'; PT: 'A fotografia está danificada, só se conserva uma parte.'; AF: 'Die foto is beskadig, net ’n deel daarvan het behoue gebly.'),
    (EN: 'This file cannot be opened.'; PL: 'Tego pliku nie da się otworzyć.'; CS: 'Tento soubor nelze otevřít.';
     FR: 'Ce fichier ne peut pas être ouvert.'; DE: 'Diese Datei lässt sich nicht öffnen.'; IT: 'Impossibile aprire questo file.';
     ES: 'No se puede abrir este archivo.'; PT: 'Não é possível abrir este ficheiro.'; AF: 'Hierdie lêer kan nie oopgemaak word nie.'),
    (EN: 'Only part of the file could be read. The disk or memory card may be failing.'; PL: 'Udało się odczytać tylko część pliku. Dysk albo karta pamięci może być uszkodzona.'; CS: 'Podařilo se přečíst jen část souboru. Disk nebo paměťová karta mohou být poškozené.';
     FR: 'Seule une partie du fichier a pu être lue. Le disque ou la carte mémoire est peut-être défectueux.'; DE: 'Nur ein Teil der Datei konnte gelesen werden. Der Datenträger oder die Speicherkarte ist möglicherweise defekt.'; IT: 'È stato possibile leggere solo una parte del file. Il disco o la scheda di memoria potrebbe essere difettoso.';
     ES: 'Solo se ha podido leer una parte del archivo. Es posible que el disco o la tarjeta de memoria estén fallando.'; PT: 'Só foi possível ler uma parte do ficheiro. O disco ou o cartão de memória pode estar avariado.'; AF: 'Net ’n deel van die lêer kon gelees word. Die skyf of geheuekaart is dalk foutief.'),
    (EN: 'A complete thumbnail of the photo was found: %s.'; PL: 'Znaleziono całą miniaturę zdjęcia: %s.'; CS: 'Nalezen celý náhled fotografie: %s.';
     FR: 'Une miniature complète de la photo a été trouvée : %s.'; DE: 'Ein vollständiges Vorschaubild des Fotos wurde gefunden: %s.'; IT: 'È stata trovata una miniatura completa della foto: %s.';
     ES: 'Se ha encontrado una miniatura completa de la foto: %s.'; PT: 'Foi encontrada uma miniatura completa da fotografia: %s.'; AF: '’n Volledige kleinkiekie van die foto is gevind: %s.'),
    (EN: 'The complete photo was found in a smaller size: %s.'; PL: 'Znaleziono całe zdjęcie w mniejszym rozmiarze: %s.'; CS: 'Nalezena celá fotografie v menší velikosti: %s.';
     FR: 'La photo complète a été trouvée dans une taille plus petite : %s.'; DE: 'Das vollständige Foto wurde in kleinerer Größe gefunden: %s.'; IT: 'È stata trovata la foto completa in dimensioni ridotte: %s.';
     ES: 'Se ha encontrado la foto completa en un tamaño menor: %s.'; PT: 'Foi encontrada a fotografia completa num tamanho menor: %s.'; AF: 'Die volledige foto is in ’n kleiner grootte gevind: %s.'),
    (EN: 'No photo found. There is only an album cover from an MP3 file: %s.'; PL: 'Nie znaleziono zdjęcia. Jest tylko okładka płyty z pliku MP3: %s.'; CS: 'Fotografie nebyla nalezena. Je zde jen obal alba ze souboru MP3: %s.';
     FR: 'Aucune photo trouvée. Il n’y a qu’une pochette d’album provenant d’un fichier MP3 : %s.'; DE: 'Kein Foto gefunden. Es gibt nur ein Albumcover aus einer MP3-Datei: %s.'; IT: 'Nessuna foto trovata. C’è solo la copertina di un album da un file MP3: %s.';
     ES: 'No se ha encontrado ninguna foto. Solo hay una carátula de un archivo MP3: %s.'; PT: 'Nenhuma fotografia encontrada. Há apenas a capa de um álbum de um ficheiro MP3: %s.'; AF: 'Geen foto gevind nie. Daar is net ’n albumomslag uit ’n MP3-lêer: %s.'),
    (EN: 'An image that may not belong to this photo was found: %s.'; PL: 'Znaleziono obraz, który może nie należeć do tego zdjęcia: %s.'; CS: 'Nalezen obrázek, který možná nepatří k této fotografii: %s.';
     FR: 'Une image qui n’appartient peut-être pas à cette photo a été trouvée : %s.'; DE: 'Ein Bild wurde gefunden, das möglicherweise nicht zu diesem Foto gehört: %s.'; IT: 'È stata trovata un’immagine che potrebbe non appartenere a questa foto: %s.';
     ES: 'Se ha encontrado una imagen que quizá no pertenezca a esta foto: %s.'; PT: 'Foi encontrada uma imagem que pode não pertencer a esta fotografia: %s.'; AF: '’n Beeld wat dalk nie by hierdie foto hoort nie, is gevind: %s.'),
    (EN: 'There is no other image in the file.'; PL: 'Innego obrazu w pliku nie ma.'; CS: 'Jiný obrázek v souboru není.';
     FR: 'Le fichier ne contient aucune autre image.'; DE: 'Die Datei enthält kein weiteres Bild.'; IT: 'Nel file non ci sono altre immagini.';
     ES: 'No hay ninguna otra imagen en el archivo.'; PT: 'Não há outra imagem no ficheiro.'; AF: 'Daar is geen ander beeld in die lêer nie.'),
    (EN: 'There is nothing to recover in this file.'; PL: 'W tym pliku nie ma nic do odzyskania.'; CS: 'V tomto souboru není co obnovit.';
     FR: 'Il n’y a rien à récupérer dans ce fichier.'; DE: 'In dieser Datei gibt es nichts wiederherzustellen.'; IT: 'In questo file non c’è nulla da recuperare.';
     ES: 'No hay nada que recuperar en este archivo.'; PT: 'Não há nada a recuperar neste ficheiro.'; AF: 'Daar is niks om uit hierdie lêer te herwin nie.'),
    (EN: 'Saved:'; PL: 'Zapisano:'; CS: 'Uloženo:';
     FR: 'Enregistré :'; DE: 'Gespeichert:'; IT: 'Salvato:';
     ES: 'Guardado:'; PT: 'Guardado:'; AF: 'Gestoor:'),
    (EN: 'Files checked: %d. Damaged: %d. Images recovered: %d.'; PL: 'Sprawdzono plików: %d. Uszkodzone: %d. Odzyskano obrazów: %d.'; CS: 'Zkontrolováno souborů: %d. Poškozené: %d. Obnoveno obrázků: %d.';
     FR: 'Fichiers vérifiés : %d. Endommagés : %d. Images récupérées : %d.'; DE: 'Geprüfte Dateien: %d. Beschädigt: %d. Wiederhergestellte Bilder: %d.'; IT: 'File controllati: %d. Danneggiati: %d. Immagini recuperate: %d.';
     ES: 'Archivos comprobados: %d. Dañados: %d. Imágenes recuperadas: %d.'; PT: 'Ficheiros verificados: %d. Danificados: %d. Imagens recuperadas: %d.'; AF: 'Lêers nagegaan: %d. Beskadig: %d. Beelde herwin: %d.'),
    (EN: 'Not checked, no codec: %d.'; PL: 'Nie sprawdzono z braku kodeka: %d.'; CS: 'Nezkontrolováno kvůli chybějícímu kodeku: %d.';
     FR: 'Non vérifiés, codec manquant : %d.'; DE: 'Nicht geprüft, Codec fehlt: %d.'; IT: 'Non controllati, codec mancante: %d.';
     ES: 'No comprobados, falta el códec: %d.'; PT: 'Não verificados, falta o codec: %d.'; AF: 'Nie nagegaan nie, kodek ontbreek: %d.'),
    (EN: 'Incomplete thumbnail'; PL: 'Niepełna miniatura'; CS: 'Neúplný náhled';
     FR: 'Miniature incomplète'; DE: 'Unvollständiges Vorschaubild'; IT: 'Miniatura incompleta';
     ES: 'Miniatura incompleta'; PT: 'Miniatura incompleta'; AF: 'Onvolledige kleinkiekie'),
    (EN: 'Part of the thumbnail of the photo was found: %s.'; PL: 'Znaleziono część miniatury zdjęcia: %s.'; CS: 'Nalezena část náhledu fotografie: %s.';
     FR: 'Une partie de la miniature de la photo a été trouvée : %s.'; DE: 'Ein Teil des Vorschaubilds des Fotos wurde gefunden: %s.'; IT: 'È stata trovata una parte della miniatura della foto: %s.';
     ES: 'Se ha encontrado una parte de la miniatura de la foto: %s.'; PT: 'Foi encontrada uma parte da miniatura da fotografia: %s.'; AF: '’n Deel van die foto se kleinkiekie is gevind: %s.'),
    (EN: 'Show what was found...'; PL: 'Pokaż, co znaleziono...'; CS: 'Ukázat, co se našlo...';
     FR: 'Voir ce qui a été trouvé…'; DE: 'Fund anzeigen...'; IT: 'Mostra che cosa è stato trovato...';
     ES: 'Ver lo encontrado...'; PT: 'Ver o que foi encontrado...'; AF: 'Wys wat gevind is...'),
    (EN: 'Not checked, camera not supported: %d.'; PL: 'Nie sprawdzono, bo aparat nie jest obsługiwany: %d.'; CS: 'Nezkontrolováno, fotoaparát není podporován: %d.';
     FR: 'Non vérifiés, appareil photo non pris en charge : %d.'; DE: 'Nicht geprüft, Kamera nicht unterstützt: %d.'; IT: 'Non controllati, fotocamera non supportata: %d.';
     ES: 'No comprobados, cámara no compatible: %d.'; PT: 'Não verificados, câmara não suportada: %d.'; AF: 'Nie nagegaan nie, kamera word nie ondersteun nie: %d.'),
    (EN: 'RAW files that could not be checked: %d. Save the images found in them as well?'; PL: 'Nie można było sprawdzić plików RAW: %d. Zapisać także znalezione w nich obrazy?'; CS: 'Soubory RAW, které nebylo možné zkontrolovat: %d. Uložit i obrázky, které se v nich našly?';
     FR: 'Fichiers RAW qui n’ont pas pu être vérifiés : %d. Enregistrer aussi les images trouvées dans ces fichiers ?'; DE: 'RAW-Dateien, die nicht geprüft werden konnten: %d. Auch die darin gefundenen Bilder speichern?'; IT: 'File RAW che non è stato possibile controllare: %d. Salvare anche le immagini trovate al loro interno?';
     ES: 'Archivos RAW que no se han podido comprobar: %d. ¿Guardar también las imágenes encontradas en ellos?'; PT: 'Ficheiros RAW que não foi possível verificar: %d. Guardar também as imagens encontradas neles?'; AF: 'RAW-lêers wat nie nagegaan kon word nie: %d. Stoor ook die beelde wat daarin gevind is?'),
    (EN: 'Fill in missing part'; PL: 'Uzupełnij brakującą część'; CS: 'Doplnit chybějící část';
     FR: 'Compléter la partie manquante'; DE: 'Fehlenden Teil ergänzen'; IT: 'Completa la parte mancante';
     ES: 'Completar la parte que falta'; PT: 'Completar a parte em falta'; AF: 'Vul ontbrekende deel in'),
    (EN: 'The missing part can be filled in, but it will be blurry.'; PL: 'Brakującą część można uzupełnić, ale będzie nieostra.'; CS: 'Chybějící část lze doplnit, bude ale neostrá.';
     FR: 'La partie manquante peut être complétée, mais elle sera floue.'; DE: 'Der fehlende Teil lässt sich ergänzen, wird aber unscharf.'; IT: 'La parte mancante si può completare, ma sarà sfocata.';
     ES: 'La parte que falta se puede completar, pero quedará borrosa.'; PT: 'A parte em falta pode ser completada, mas ficará desfocada.'; AF: 'Die ontbrekende deel kan ingevul word, maar dit sal onskerp wees.'),
    (EN: 'Recovered and saved: %d'; PL: 'Odzyskane i zapisane: %d'; CS: 'Obnovené a uložené: %d';
     FR: 'Récupérées et enregistrées : %d'; DE: 'Wiederhergestellt und gespeichert: %d'; IT: 'Recuperate e salvate: %d';
     ES: 'Recuperadas y guardadas: %d'; PT: 'Recuperadas e guardadas: %d'; AF: 'Herwin en gestoor: %d'),
    (EN: 'Other images, not saved: %d'; PL: 'Pozostałe obrazy, niezapisane: %d'; CS: 'Ostatní obrázky, neuložené: %d';
     FR: 'Autres images, non enregistrées : %d'; DE: 'Weitere Bilder, nicht gespeichert: %d'; IT: 'Altre immagini, non salvate: %d';
     ES: 'Otras imágenes, no guardadas: %d'; PT: 'Outras imagens, não guardadas: %d'; AF: 'Ander beelde, nie gestoor nie: %d'),
    (EN: 'Nothing found: %d'; PL: 'Nic nie znaleziono: %d'; CS: 'Nic nenalezeno: %d';
     FR: 'Rien trouvé : %d'; DE: 'Nichts gefunden: %d'; IT: 'Nessun risultato: %d';
     ES: 'Nada encontrado: %d'; PT: 'Nada encontrado: %d'; AF: 'Niks gevind nie: %d'),
    (EN: 'Leave unchanged'; PL: 'Zostaw bez zmian'; CS: 'Ponechat beze změny';
     FR: 'Laisser tel quel'; DE: 'Unverändert lassen'; IT: 'Lascia com''è';
     ES: 'Dejar como está'; PT: 'Deixar como está'; AF: 'Laat onveranderd'),
    (EN: 'You can fill in the missing part (it will be blurry) or see what was found.'; PL: 'Można uzupełnić brakującą część (będzie nieostra) albo zobaczyć, co znaleziono.'; CS: 'Lze doplnit chybějící část (bude neostrá), nebo si prohlédnout, co se našlo.';
     FR: 'Il est possible de compléter la partie manquante (elle sera floue) ou de voir ce qui a été trouvé.'; DE: 'Der fehlende Teil lässt sich ergänzen (er wird unscharf), oder der Fund lässt sich ansehen.'; IT: 'Si può completare la parte mancante (sarà sfocata) oppure vedere che cosa è stato trovato.';
     ES: 'Se puede completar la parte que falta (quedará borrosa) o ver lo que se ha encontrado.'; PT: 'É possível completar a parte em falta (ficará desfocada) ou ver o que foi encontrado.'; AF: 'Die ontbrekende deel kan ingevul word (dit sal onskerp wees), of ''n mens kan kyk wat gevind is.'),
    (EN: 'Effect brush'; PL: 'Pędzel efektu'; CS: 'Štětec efektu';
     FR: 'Pinceau d’effet'; DE: 'Effektpinsel'; IT: 'Pennello effetto';
     ES: 'Pincel de efecto'; PT: 'Pincel de efeito'; AF: 'Effekkwas'),
    (EN: 'Effect'; PL: 'Efekt'; CS: 'Efekt';
     FR: 'Effet'; DE: 'Effekt'; IT: 'Effetto';
     ES: 'Efecto'; PT: 'Efeito'; AF: 'Effek'),
    (EN: 'Paint in effect'; PL: 'Wmaluj efekt'; CS: 'Vmalovat efekt';
     FR: 'Peindre l’effet'; DE: 'Effekt einmalen'; IT: 'Dipingi effetto';
     ES: 'Pintar el efecto'; PT: 'Pintar o efeito'; AF: 'Verf effek in'),
    (EN: 'Wipe off effect'; PL: 'Zetrzyj efekt'; CS: 'Setřít efekt';
     FR: 'Effacer l’effet'; DE: 'Effekt wegwischen'; IT: 'Cancella effetto';
     ES: 'Borrar el efecto'; PT: 'Apagar o efeito'; AF: 'Vee effek af'),
    (EN: 'Undo the whole effect'; PL: 'Cofnij efekt z całości'; CS: 'Vrátit celý efekt';
     FR: 'Annuler tout l’effet'; DE: 'Gesamten Effekt rückgängig machen'; IT: 'Annulla tutto l’effetto';
     ES: 'Deshacer todo el efecto'; PT: 'Anular todo o efeito'; AF: 'Ontdoen die hele effek'),
    (EN: 'Right button undoes the painting'; PL: 'Prawy przycisk cofa malowanie'; CS: 'Pravé tlačítko vrací malování';
     FR: 'Le bouton droit annule la peinture'; DE: 'Rechte Taste macht das Malen rückgängig'; IT: 'Il pulsante destro annulla la pittura';
     ES: 'El botón derecho deshace lo pintado'; PT: 'O botão direito anula a pintura'; AF: 'Regterknoppie maak die verfwerk ongedaan'),
    (EN: 'Apply an effect or a correction first'; PL: 'Najpierw zastosuj efekt lub korektę'; CS: 'Nejprve použijte efekt nebo korekci';
     FR: 'Appliquer d’abord un effet ou une correction'; DE: 'Zuerst einen Effekt oder eine Korrektur anwenden'; IT: 'Applicare prima un effetto o una correzione';
     ES: 'Aplicar primero un efecto o una corrección'; PT: 'Aplicar primeiro um efeito ou uma correção'; AF: 'Pas eers ’n effek of ’n regstelling toe'),
    (EN: 'Paints the last effect into chosen places or wipes it off'; PL: 'Wmalowuje ostatni efekt w wybrane miejsca albo go ściera'; CS: 'Vmaluje poslední efekt do vybraných míst nebo ho setře';
     FR: 'Peint le dernier effet aux endroits choisis ou l’efface'; DE: 'Malt den letzten Effekt an gewählten Stellen ein oder wischt ihn weg'; IT: 'Dipinge l’ultimo effetto nei punti scelti o lo cancella';
     ES: 'Pinta el último efecto en los lugares elegidos o lo borra'; PT: 'Pinta o último efeito nos locais escolhidos ou apaga-o'; AF: 'Verf die laaste effek op gekose plekke in of vee dit af'),
    (EN: 'Not enough memory to keep the effect'; PL: 'Za mało pamięci, żeby zapamiętać efekt'; CS: 'Nedostatek paměti k zapamatování efektu';
     FR: 'Mémoire insuffisante pour conserver l’effet'; DE: 'Zu wenig Speicher, um den Effekt zu behalten'; IT: 'Memoria insufficiente per conservare l’effetto';
     ES: 'Memoria insuficiente para conservar el efecto'; PT: 'Memória insuficiente para guardar o efeito'; AF: 'Te min geheue om die effek te bewaar'),
    (EN: 'This PICT file cannot be opened because it contains a vector drawing or an unsupported type of image.'; PL: 'Tego pliku PICT nie da się otworzyć, bo zawiera rysunek wektorowy albo nieobsługiwany rodzaj obrazu.'; CS: 'Tento soubor PICT nelze otevřít, protože obsahuje vektorovou kresbu nebo nepodporovaný typ obrazu.';
     FR: 'Impossible d’ouvrir ce fichier PICT, car il contient un dessin vectoriel ou un type d’image non pris en charge.'; DE: 'Diese PICT-Datei kann nicht geöffnet werden, weil sie eine Vektorzeichnung oder eine nicht unterstützte Bildart enthält.'; IT: 'Impossibile aprire questo file PICT perché contiene un disegno vettoriale o un tipo di immagine non supportato.';
     ES: 'No se puede abrir este archivo PICT porque contiene un dibujo vectorial o un tipo de imagen no compatible.'; PT: 'Não é possível abrir este ficheiro PICT porque contém um desenho vetorial ou um tipo de imagem não suportado.'; AF: 'Hierdie PICT-lêer kan nie oopgemaak word nie, want dit bevat ’n vektortekening of ’n beeldtipe wat nie ondersteun word nie.'),
    (EN: 'Colours from a photo...'; PL: 'Kolorystyka ze zdjęcia...'; CS: 'Barevnost podle fotografie...';
     FR: 'Couleurs d’après une photo…'; DE: 'Farben aus einem Foto...'; IT: 'Colori da una foto...';
     ES: 'Colores de otra foto...'; PT: 'Cores de outra fotografia...'; AF: 'Kleure uit ''n foto...'),
    (EN: 'Colours from a photo'; PL: 'Kolorystyka ze zdjęcia'; CS: 'Barevnost podle fotografie';
     FR: 'Couleurs d’après une photo'; DE: 'Farben aus einem Foto'; IT: 'Colori da una foto';
     ES: 'Colores de otra foto'; PT: 'Cores de outra fotografia'; AF: 'Kleure uit ''n foto'),
    (EN: 'Take the brightness, saturation and colour tint from another photo'; PL: 'Przejmuje jasność, nasycenie i barwę z innego zdjęcia'; CS: 'Převzít jas, sytost a barevný nádech z jiné fotografie';
     FR: 'Reprendre la luminosité, la saturation et la teinte d’une autre photo'; DE: 'Helligkeit, Sättigung und Farbstimmung von einem anderen Foto übernehmen'; IT: 'Riprendere luminosità, saturazione e tinta da un''altra foto';
     ES: 'Tomar el brillo, la saturación y el tono de color de otra foto'; PT: 'Obter a luminosidade, a saturação e o tom de cor de outra fotografia'; AF: 'Neem die helderheid, versadiging en kleurtint van ''n ander foto oor'),
    (EN: 'Load photo...'; PL: 'Wczytaj zdjęcie...'; CS: 'Načíst fotografii...';
     FR: 'Charger une photo…'; DE: 'Foto laden...'; IT: 'Carica foto...';
     ES: 'Cargar foto...'; PT: 'Carregar fotografia...'; AF: 'Laai foto...'),
    (EN: 'Colour tint:'; PL: 'Barwa:'; CS: 'Barevný nádech:';
     FR: 'Teinte générale :'; DE: 'Farbstimmung:'; IT: 'Tinta:';
     ES: 'Tono de color:'; PT: 'Tom de cor:'; AF: 'Kleurtint:'),
    (EN: 'Temperature brush...'; PL: 'Pędzel temperatury...'; CS: 'Štětec teploty...';
     FR: 'Pinceau de température…'; DE: 'Temperaturpinsel...'; IT: 'Pennello temperatura...';
     ES: 'Pincel de temperatura...'; PT: 'Pincel de temperatura...'; AF: 'Temperatuurkwas...'),
    (EN: 'Temperature brush'; PL: 'Pędzel temperatury'; CS: 'Štětec teploty';
     FR: 'Pinceau de température'; DE: 'Temperaturpinsel'; IT: 'Pennello temperatura';
     ES: 'Pincel de temperatura'; PT: 'Pincel de temperatura'; AF: 'Temperatuurkwas'),
    (EN: 'Warms or cools the colours under the brush'; PL: 'Ociepla albo ochładza kolory pod pędzlem'; CS: 'Dělá barvy pod štětcem teplejšími nebo chladnějšími';
     FR: 'Réchauffe ou refroidit les couleurs sous le pinceau'; DE: 'Macht die Farben unter dem Pinsel wärmer oder kälter'; IT: 'Rende più caldi o più freddi i colori sotto il pennello';
     ES: 'Hace más cálidos o más fríos los colores bajo el pincel'; PT: 'Torna mais quentes ou mais frias as cores sob o pincel'; AF: 'Maak die kleure onder die kwas warmer of koeler'),
    (EN: 'Warm up'; PL: 'Ocieplanie'; CS: 'Oteplení';
     FR: 'Réchauffer'; DE: 'Wärmer'; IT: 'Riscalda';
     ES: 'Más cálido'; PT: 'Mais quente'; AF: 'Warmer'),
    (EN: 'Cool down'; PL: 'Ochładzanie'; CS: 'Ochlazení';
     FR: 'Refroidir'; DE: 'Kälter'; IT: 'Raffredda';
     ES: 'Más frío'; PT: 'Mais frio'; AF: 'Koeler'),
    (EN: 'Shadow removal'; PL: 'Usuwanie cienia'; CS: 'Odstranění stínu';
     FR: 'Suppression d’ombre'; DE: 'Schatten entfernen'; IT: 'Rimozione ombra';
     ES: 'Eliminación de sombra'; PT: 'Remoção de sombra'; AF: 'Verwyder skaduwee'),
    (EN: 'Shadow removal (experimental)...'; PL: 'Usuwanie cienia (eksperymentalne)...'; CS: 'Odstranění stínu (experimentální)...';
     FR: 'Suppression d’ombre (expérimentale)…'; DE: 'Schatten entfernen (experimentell)...'; IT: 'Rimozione ombra (sperimentale)...';
     ES: 'Eliminación de sombra (experimental)...'; PT: 'Remoção de sombra (experimental)...'; AF: 'Verwyder skaduwee (eksperimenteel)...'),
    (EN: 'Works best on books and sheets of paper. Paint roughly over the shadow, erase bright gaps with the right button. Enter applies, Esc cancels.'; PL: 'Najlepiej działa na książkach i kartkach. Zamaluj cień z grubsza, jasne prześwity zetrzyj prawym przyciskiem. Enter zatwierdza, Esc rezygnuje.'; CS: 'Nejlépe funguje u knih a listů papíru. Stín zhruba zamalujte, světlé mezery smažte pravým tlačítkem. Enter potvrdí, Esc zruší.';
     FR: 'Donne les meilleurs résultats sur les livres et les feuilles de papier. Peignez grossièrement sur l’ombre, effacez les trouées claires avec le bouton droit. Entrée applique, Échap annule.'; DE: 'Funktioniert am besten bei Büchern und Papierseiten. Schatten grob übermalen, helle Lücken mit der rechten Taste wegradieren. Enter übernimmt, Esc bricht ab.'; IT: 'Dà i risultati migliori su libri e fogli di carta. Dipingi grossolanamente sull’ombra, cancella gli spazi chiari con il pulsante destro. Invio applica, Esc annulla.';
     ES: 'Funciona mejor con libros y hojas de papel. Pinte la sombra a grandes rasgos, borre los huecos claros con el botón derecho. Intro aplica, Esc cancela.'; PT: 'Funciona melhor em livros e folhas de papel. Pinte a sombra de forma aproximada, apague as aberturas claras com o botão direito. Enter aplica, Esc cancela.'; AF: 'Werk die beste op boeke en velle papier. Verf rofweg oor die skaduwee, vee helder openinge met die regterknoppie uit. Enter pas toe, Esc kanselleer.'),
    (EN: 'Edge width'; PL: 'Szerokość brzegu'; CS: 'Šířka okraje';
     FR: 'Largeur du bord'; DE: 'Randbreite'; IT: 'Larghezza del bordo';
     ES: 'Anchura del borde'; PT: 'Largura do contorno'; AF: 'Randbreedte'),
    (EN: 'Too little lit area around the shadow.'; PL: 'Zbyt mało oświetlonego miejsca wokół cienia.'; CS: 'Kolem stínu je příliš málo osvětlené plochy.';
     FR: 'Zone éclairée insuffisante autour de l’ombre.'; DE: 'Zu wenig beleuchtete Fläche um den Schatten.'; IT: 'Area illuminata insufficiente intorno all’ombra.';
     ES: 'Zona iluminada insuficiente alrededor de la sombra.'; PT: 'Área iluminada insuficiente à volta da sombra.'; AF: 'Te min verligte area rondom die skaduwee.'),
    (EN: 'Paint over'; PL: 'Zamalowanie'; CS: 'Zamalování';
     FR: 'Peindre sur l’ombre'; DE: 'Übermalen'; IT: 'Dipingi sull’ombra';
     ES: 'Pintar la sombra'; PT: 'Pintar a sombra'; AF: 'Verf oor'),
    (EN: 'Samples'; PL: 'Próbki'; CS: 'Vzorky';
     FR: 'Échantillons'; DE: 'Proben'; IT: 'Campioni';
     ES: 'Muestras'; PT: 'Amostras'; AF: 'Monsters'),
    (EN: 'Click a lit place, then the same surface in the shadow. Drag to draw a line the shadow will not cross. The right button deletes, Enter applies, Esc cancels.'; PL: 'Kliknij miejsce w świetle, potem to samo tło w cieniu. Przeciągnięciem narysuj linię, której cień nie przekroczy. Prawy przycisk kasuje, Enter zatwierdza, Esc rezygnuje.'; CS: 'Klikněte na osvětlené místo, potom na stejný povrch ve stínu. Tažením nakreslete čáru, kterou stín nepřekročí. Pravé tlačítko maže, Enter potvrdí, Esc zruší.';
     FR: 'Cliquez sur un endroit éclairé, puis sur la même surface dans l’ombre. Faites glisser pour tracer une ligne que l’ombre ne franchira pas. Le bouton droit efface, Entrée applique, Échap annule.'; DE: 'Klicken Sie auf eine beleuchtete Stelle, dann auf dieselbe Oberfläche im Schatten. Durch Ziehen entsteht eine Linie, die der Schatten nicht überschreitet. Die rechte Taste löscht, Enter übernimmt, Esc bricht ab.'; IT: 'Fai clic su un punto illuminato, poi sulla stessa superficie in ombra. Trascina per tracciare una linea che l’ombra non supererà. Il pulsante destro cancella, Invio applica, Esc annulla.';
     ES: 'Haga clic en un lugar iluminado y después en la misma superficie en sombra. Arrastre para trazar una línea que la sombra no cruzará. El botón derecho borra, Intro aplica, Esc cancela.'; PT: 'Clique num local iluminado e depois na mesma superfície à sombra. Arraste para traçar uma linha que a sombra não ultrapassará. O botão direito apaga, Enter aplica, Esc cancela.'; AF: 'Klik op ’n verligte plek, dan op dieselfde oppervlak in die skaduwee. Sleep om ’n lyn te trek wat die skaduwee nie sal oorsteek nie. Die regterknoppie vee uit, Enter pas toe, Esc kanselleer.'),
    (EN: 'Reach'; PL: 'Zasięg'; CS: 'Dosah';
     FR: 'Étendue'; DE: 'Reichweite'; IT: 'Estensione';
     ES: 'Alcance'; PT: 'Alcance'; AF: 'Reikwydte'),
    (EN: 'Take each pair of samples from the same surface: first in the light, then in the shadow.'; PL: 'Każdą parę próbek weź z tego samego tła: najpierw w świetle, potem w cieniu.'; CS: 'Každou dvojici vzorků vezměte ze stejného povrchu: nejdříve na světle, potom ve stínu.';
     FR: 'Prenez chaque paire d’échantillons sur la même surface : d’abord dans la lumière, puis dans l’ombre.'; DE: 'Nehmen Sie jedes Probenpaar von derselben Oberfläche: zuerst im Licht, dann im Schatten.'; IT: 'Prendi ogni coppia di campioni dalla stessa superficie: prima in luce, poi in ombra.';
     ES: 'Tome cada par de muestras de la misma superficie: primero en la luz, después en la sombra.'; PT: 'Retire cada par de amostras da mesma superfície: primeiro na luz, depois na sombra.'; AF: 'Neem elke paar monsters van dieselfde oppervlak: eers in die lig, dan in die skaduwee.'),
    (EN: 'The image is too large to process in 32-bit mode.'; PL: 'Obraz jest za duży do przetworzenia w trybie 32-bitowym.'; CS: 'Obrázek je příliš velký pro zpracování ve 32bitovém režimu.';
     FR: 'L’image est trop grande pour être traitée en mode 32 bits.'; DE: 'Das Bild ist zu groß für die Verarbeitung im 32-Bit-Modus.'; IT: 'L’immagine è troppo grande per essere elaborata in modalità a 32 bit.';
     ES: 'La imagen es demasiado grande para procesarla en modo de 32 bits.'; PT: 'A imagem é demasiado grande para ser processada em modo de 32 bits.'; AF: 'Die beeld is te groot om in 32-bis-modus te verwerk.'),
    (EN: 'Apply'; PL: 'Zastosuj'; CS: 'Použít';
     FR: 'Appliquer'; DE: 'Übernehmen'; IT: 'Applica';
     ES: 'Aplicar'; PT: 'Aplicar'; AF: 'Pas toe'),
    (EN: 'Show effect'; PL: 'Pokaż efekt'; CS: 'Zobrazit efekt';
     FR: 'Afficher l’effet'; DE: 'Effekt anzeigen'; IT: 'Mostra effetto';
     ES: 'Mostrar efecto'; PT: 'Mostrar efeito'; AF: 'Wys effek'),
    (EN: 'Macintosh...'; PL: 'Macintosh...'; CS: 'Macintosh...';
     FR: 'Macintosh…'; DE: 'Macintosh...'; IT: 'Macintosh...';
     ES: 'Macintosh...'; PT: 'Macintosh...'; AF: 'Macintosh...'),
    (EN: 'Macintosh'; PL: 'Macintosh'; CS: 'Macintosh';
     FR: 'Macintosh'; DE: 'Macintosh'; IT: 'Macintosh';
     ES: 'Macintosh'; PT: 'Macintosh'; AF: 'Macintosh'),
    (EN: 'Map to a classic Macintosh palette with dithering'; PL: 'Mapowanie do palety dawnego Macintosha z roztrząsaniem'; CS: 'Mapovat na paletu klasického Macintoshe s ditheringem';
     FR: 'Convertir vers une palette de Macintosh classique avec tramage'; DE: 'Auf eine Palette des klassischen Macintosh mit Dithering abbilden'; IT: 'Converti in una tavolozza del Macintosh classico con retinatura';
     ES: 'Convertir a una paleta del Macintosh clásico con difuminado'; PT: 'Converter para uma paleta do Macintosh clássico com reticulação'; AF: 'Karteer na ''n klassieke Macintosh-palet met dither'),
    (EN: 'Black and white'; PL: 'Czarno-biała'; CS: 'Černobílá';
     FR: 'Noir et blanc'; DE: 'Schwarzweiß'; IT: 'Bianco e nero';
     ES: 'Blanco y negro'; PT: 'Preto e branco'; AF: 'Swart en wit'),
    (EN: '16 colours'; PL: '16 kolorów'; CS: '16 barev';
     FR: '16 couleurs'; DE: '16 Farben'; IT: '16 colori';
     ES: '16 colores'; PT: '16 cores'; AF: '16 kleure'),
    (EN: '256 colours'; PL: '256 kolorów'; CS: '256 barev';
     FR: '256 couleurs'; DE: '256 Farben'; IT: '256 colori';
     ES: '256 colores'; PT: '256 cores'; AF: '256 kleure'),
    (EN: 'Shadow removal (experimental)'; PL: 'Usuwanie cienia (eksperymentalne)'; CS: 'Odstranění stínu (experimentální)';
     FR: 'Suppression d’ombre (expérimentale)'; DE: 'Schatten entfernen (experimentell)'; IT: 'Rimozione ombra (sperimentale)';
     ES: 'Eliminación de sombra (experimental)'; PT: 'Remoção de sombra (experimental)'; AF: 'Verwyder skaduwee (eksperimenteel)'),
    (EN: 'Finger over the lens (experimental)'; PL: 'Palec na obiektywie (eksperymentalne)'; CS: 'Prst na objektivu (experimentální)';
     FR: 'Doigt sur l''objectif (expérimental)'; DE: 'Finger vor dem Objektiv (experimentell)'; IT: 'Dito sull''obiettivo (sperimentale)';
     ES: 'Dedo en el objetivo (experimental)'; PT: 'Dedo na objetiva (experimental)'; AF: 'Vinger voor die lens (eksperimenteel)'),
    (EN: 'Comic – dots'; PL: 'Komiks — kropki'; CS: 'Komiks – tečky';
     FR: 'Bande dessinée – points'; DE: 'Comic – Punkte'; IT: 'Fumetto – punti';
     ES: 'Cómic – puntos'; PT: 'Banda desenhada – pontos'; AF: 'Strokiesprent – kolletjies'),
    (EN: 'Reverse ink order'; PL: 'Odwrotna kolejność farb'; CS: 'Obrácené pořadí barev';
     FR: 'Ordre des encres inversé'; DE: 'Umgekehrte Farbreihenfolge'; IT: 'Ordine inverso degli inchiostri';
     ES: 'Orden inverso de las tintas'; PT: 'Ordem inversa das tintas'; AF: 'Omgekeerde inkvolgorde'),
    (EN: 'Tiles per row: about %s'; PL: 'Płytek w rzędzie: ok. %s'; CS: 'Dlaždic v řadě: asi %s';
     FR: 'Carreaux par rangée : env. %s'; DE: 'Fliesen pro Reihe: ca. %s'; IT: 'Tessere per fila: circa %s';
     ES: 'Teselas por fila: aprox. %s'; PT: 'Ladrilhos por fila: aprox. %s'; AF: 'Teëls per ry: ongeveer %s'),
    (EN: 'Only one program window'; PL: 'Tylko jedno okno programu'; CS: 'Jen jedno okno programu';
     FR: 'Une seule fenêtre du programme'; DE: 'Nur ein Programmfenster'; IT: 'Una sola finestra del programma';
     ES: 'Una sola ventana del programa'; PT: 'Apenas uma janela do programa'; AF: 'Slegs een programvenster'),
    (EN: 'Computer screen'; PL: 'Ekran komputera'; CS: 'Obrazovka počítače';
     FR: 'Écran d’ordinateur'; DE: 'Computerbildschirm'; IT: 'Schermo del computer';
     ES: 'Pantalla del ordenador'; PT: 'Ecrã do computador'; AF: 'Rekenaarskerm'),
    (EN: '256 × 192 pixels and two colours in each 8 × 8 cell, as on the real screen'; PL: '256 × 192 piksele i dwa kolory w każdym polu 8 × 8, jak na prawdziwym ekranie'; CS: '256 × 192 pixelů a dvě barvy v každém poli 8 × 8, jako na skutečné obrazovce';
     FR: '256 × 192 pixels et deux couleurs par case de 8 × 8, comme sur le véritable écran'; DE: '256 × 192 Pixel und zwei Farben je 8 × 8-Feld, wie auf dem echten Bildschirm'; IT: '256 × 192 pixel e due colori in ogni riquadro 8 × 8, come sullo schermo reale';
     ES: '256 × 192 píxeles y dos colores en cada celda de 8 × 8, como en la pantalla real'; PT: '256 × 192 píxeis e duas cores em cada célula de 8 × 8, como no ecrã real'; AF: '256 × 192 pixels en twee kleure in elke 8 × 8-blok, soos op die regte skerm'),
    (EN: '160 × 200 pixels and four colours in each 4 × 8 cell, as on the real screen'; PL: '160 × 200 pikseli i cztery kolory w każdym polu 4 × 8, jak na prawdziwym ekranie'; CS: '160 × 200 pixelů a čtyři barvy v každém poli 4 × 8, jako na skutečné obrazovce';
     FR: '160 × 200 pixels et quatre couleurs par case de 4 × 8, comme sur le véritable écran'; DE: '160 × 200 Pixel und vier Farben je 4 × 8-Feld, wie auf dem echten Bildschirm'; IT: '160 × 200 pixel e quattro colori in ogni riquadro 4 × 8, come sullo schermo reale';
     ES: '160 × 200 píxeles y cuatro colores en cada celda de 4 × 8, como en la pantalla real'; PT: '160 × 200 píxeis e quatro cores em cada célula de 4 × 8, como no ecrã real'; AF: '160 × 200 pixels en vier kleure in elke 4 × 8-blok, soos op die regte skerm'),
    (EN: '%d files already exist in the output folder. What should be done with them?'; PL: 'Liczba plików, które już są w folderze docelowym: %d. Co z nimi zrobić?'; CS: 'Počet souborů, které už ve výstupní složce jsou: %d. Co s nimi udělat?';
     FR: 'Nombre de fichiers déjà présents dans le dossier de sortie : %d. Que faut-il en faire ?'; DE: 'Anzahl der Dateien, die im Zielordner bereits vorhanden sind: %d. Was soll mit ihnen geschehen?'; IT: 'Numero di file già presenti nella cartella di destinazione: %d. Che cosa farne?';
     ES: 'Número de archivos que ya existen en la carpeta de destino: %d. ¿Qué hacer con ellos?'; PT: 'Número de ficheiros que já existem na pasta de destino: %d. O que fazer com eles?'; AF: 'Aantal lêers wat reeds in die uitvoervouer is: %d. Wat moet daarmee gedoen word?'),
    (EN: 'Save list...'; PL: 'Zapisz listę...'; CS: 'Uložit seznam...';
     FR: 'Enregistrer la liste…'; DE: 'Liste speichern...'; IT: 'Salva elenco...';
     ES: 'Guardar lista...'; PT: 'Guardar lista...'; AF: 'Stoor lys...'),
    (EN: 'Skipped (already in the output folder)'; PL: 'Pominięte (są już w folderze docelowym)'; CS: 'Přeskočené (už jsou ve výstupní složce)';
     FR: 'Ignorés (déjà présents dans le dossier de sortie)'; DE: 'Übersprungen (bereits im Zielordner)'; IT: 'Ignorati (già presenti nella cartella di destinazione)';
     ES: 'Omitidos (ya están en la carpeta de destino)'; PT: 'Ignorados (já estão na pasta de destino)'; AF: 'Oorgeslaan (reeds in die uitvoervouer)'),
    (EN: 'Shift + mouse wheel'; PL: 'Shift + kółko myszy'; CS: 'Shift + kolečko myši';
     FR: 'Maj + molette de la souris'; DE: 'Umschalt + Mausrad'; IT: 'Maiusc + rotellina del mouse';
     ES: 'Mayús + rueda del ratón'; PT: 'Shift + roda do rato'; AF: 'Shift + muiswiel'),
    (EN: 'Off'; PL: 'Wyłączony'; CS: 'Vypnuto';
     FR: 'Désactivé'; DE: 'Aus'; IT: 'Disattivato';
     ES: 'Desactivada'; PT: 'Desativado'; AF: 'Af'),
    (EN: 'The photo keeps its size, the screen pixels are enlarged'; PL: 'Zdjęcie zachowuje wymiary, powiększone są piksele ekranu'; CS: 'Fotografie si zachová rozměry, zvětší se pixely obrazovky';
     FR: 'La photo garde ses dimensions, les pixels de l’écran sont agrandis'; DE: 'Das Foto behält seine Größe, die Bildschirmpixel werden vergrößert'; IT: 'La foto mantiene le sue dimensioni, i pixel dello schermo vengono ingranditi';
     ES: 'La foto conserva sus dimensiones, los píxeles de la pantalla se amplían'; PT: 'A fotografia mantém as dimensões, os píxeis do ecrã são ampliados'; AF: 'Die foto behou sy afmetings, die skerm se pixels word vergroot'),
    (EN: 'Workbench 1.x palette (OCS)...'; PL: 'Paleta Workbench 1.x (OCS)...'; CS: 'Paleta Workbench 1.x (OCS)...';
     FR: 'Palette Workbench 1.x (OCS)…'; DE: 'Workbench 1.x Palette (OCS)...'; IT: 'Tavolozza Workbench 1.x (OCS)...';
     ES: 'Paleta Workbench 1.x (OCS)...'; PT: 'Paleta Workbench 1.x (OCS)...'; AF: 'Workbench 1.x-palet (OCS)...'),
    (EN: 'Workbench 2.x/3.x palette...'; PL: 'Paleta Workbench 2.x/3.x...'; CS: 'Paleta Workbench 2.x/3.x...';
     FR: 'Palette Workbench 2.x/3.x…'; DE: 'Workbench 2.x/3.x Palette...'; IT: 'Tavolozza Workbench 2.x/3.x...';
     ES: 'Paleta Workbench 2.x/3.x...'; PT: 'Paleta Workbench 2.x/3.x...'; AF: 'Workbench 2.x/3.x-palet...'),
    (EN: 'HAM6 - 16 colours + Hold-Modify...'; PL: 'HAM6 — 16 kolorów + Hold-Modify...'; CS: 'HAM6 - 16 barev + Hold-Modify...';
     FR: 'HAM6 - 16 couleurs + Hold-Modify…'; DE: 'HAM6 - 16 Farben + Hold-Modify...'; IT: 'HAM6 - 16 colori + Hold-Modify...';
     ES: 'HAM6 - 16 colores + Hold-Modify...'; PT: 'HAM6 - 16 cores + Hold-Modify...'; AF: 'HAM6 - 16 kleure + Hou-Wysig...'),
    (EN: 'HAM8 - 64 colours + Hold-Modify...'; PL: 'HAM8 — 64 kolory + Hold-Modify...'; CS: 'HAM8 - 64 barev + Hold-Modify...';
     FR: 'HAM8 - 64 couleurs + Hold-Modify…'; DE: 'HAM8 - 64 Farben + Hold-Modify...'; IT: 'HAM8 - 64 colori + Hold-Modify...';
     ES: 'HAM8 - 64 colores + Hold-Modify...'; PT: 'HAM8 - 64 cores + Hold-Modify...'; AF: 'HAM8 - 64 kleure + Hou-Wysig...'),
    (EN: '512 × 342 (early Macintosh)'; PL: '512 × 342 (pierwsze Macintoshe)'; CS: '512 × 342 (první Macintoshe)';
     FR: '512 × 342 (premiers Macintosh)'; DE: '512 × 342 (früher Macintosh)'; IT: '512 × 342 (primi Macintosh)';
     ES: '512 × 342 (primeros Macintosh)'; PT: '512 × 342 (primeiros Macintosh)'; AF: '512 × 342 (vroeë Macintosh)'),
    (EN: 'Screen angle:'; PL: 'Kąt sita:'; CS: 'Úhel síta:';
     FR: 'Angle de trame :'; DE: 'Rasterwinkel:'; IT: 'Angolo del retino:';
     ES: 'Ángulo de la trama:'; PT: 'Ângulo da retícula:'; AF: 'Rasterhoek:'),
    (EN: 'Screen ruling:'; PL: 'Sito:'; CS: 'Síto:';
     FR: 'Linéature :'; DE: 'Rasterweite:'; IT: 'Lineatura:';
     ES: 'Lineatura:'; PT: 'Lineatura:'; AF: 'Rasterfynheid:'),
    (EN: 'Paper size:'; PL: 'Kartka:'; CS: 'Formát papíru:';
     FR: 'Format du papier :'; DE: 'Papierformat:'; IT: 'Formato carta:';
     ES: 'Tamaño del papel:'; PT: 'Formato do papel:'; AF: 'Papiergrootte:'),
    (EN: 'Automatic (fits the photo)'; PL: 'Automatyczne (do zdjęcia)'; CS: 'Automatické (podle fotografie)';
     FR: 'Automatique (selon la photo)'; DE: 'Automatisch (passend zum Foto)'; IT: 'Automatica (in base alla foto)';
     ES: 'Automática (según la foto)'; PT: 'Automática (conforme a fotografia)'; AF: 'Outomaties (pas by die foto)'),
    (EN: 'Rows of dots per inch of the print. Automatic chooses the dot size from the photo.'; PL: 'Liczba rzędów kropek na cal odbitki. Automatyczne dobiera wielkość kropki do zdjęcia.'; CS: 'Počet řad bodů na palec výtisku. Automatické volí velikost bodu podle fotografie.';
     FR: 'Nombre de rangées de points par pouce sur le tirage. Automatique adapte la taille du point à la photo.'; DE: 'Punktreihen pro Zoll im Druck. Automatisch richtet die Punktgröße nach dem Foto.'; IT: 'File di punti per pollice sulla stampa. Automatica adatta la dimensione del punto alla foto.';
     ES: 'Filas de puntos por pulgada en la copia impresa. Automática adapta el tamaño del punto a la foto.'; PT: 'Linhas de pontos por polegada na impressão. Automática adapta o tamanho do ponto à fotografia.'; AF: 'Rye kolletjies per duim op die afdruk. Outomaties kies die kolgrootte volgens die foto.'),
    (EN: 'The photo fills the whole sheet, upright or sideways.'; PL: 'Zdjęcie wypełnia całą kartkę, pionowo albo poziomo.'; CS: 'Fotografie vyplní celý list, na výšku nebo na šířku.';
     FR: 'La photo remplit toute la feuille, en hauteur ou en largeur.'; DE: 'Das Foto füllt das ganze Blatt, hoch oder quer.'; IT: 'La foto riempie tutto il foglio, in verticale o in orizzontale.';
     ES: 'La foto llena toda la hoja, en vertical o en horizontal.'; PT: 'A fotografia preenche toda a folha, ao alto ou ao baixo.'; AF: 'Die foto vul die hele vel, regop of dwars.'),
    (EN: 'The photo has too few pixels for this screen. The finest that suits it: %d LPI.'; PL: 'Zdjęcie ma za mało pikseli na to sito. Najdrobniejsze odpowiednie: %d LPI.'; CS: 'Fotografie má pro toto síto příliš málo pixelů. Nejjemnější vhodné: %d LPI.';
     FR: 'La photo a trop peu de pixels pour cette trame. La plus fine qui convienne : %d LPI.'; DE: 'Das Foto hat zu wenige Pixel für dieses Raster. Das feinste geeignete: %d LPI.'; IT: 'La foto ha troppo pochi pixel per questo retino. Il più fine adatto: %d LPI.';
     ES: 'La foto tiene muy pocos píxeles para esta trama. La más fina adecuada: %d LPI.'; PT: 'A fotografia tem poucos píxeis para esta retícula. A mais fina adequada: %d LPI.'; AF: 'Die foto het te min pixels vir hierdie raster. Die fynste wat pas: %d LPI.'),
    (EN: 'The photo has too few pixels for this paper size.'; PL: 'Zdjęcie ma za mało pikseli na kartkę tej wielkości.'; CS: 'Fotografie má pro tento formát papíru příliš málo pixelů.';
     FR: 'La photo a trop peu de pixels pour ce format de papier.'; DE: 'Das Foto hat zu wenige Pixel für dieses Papierformat.'; IT: 'La foto ha troppo pochi pixel per questo formato carta.';
     ES: 'La foto tiene muy pocos píxeles para este tamaño de papel.'; PT: 'A fotografia tem poucos píxeis para este formato de papel.'; AF: 'Die foto het te min pixels vir hierdie papiergrootte.'),
    (EN: 'The "%s" function is not saved in macros.'; PL: 'Funkcja „%s” nie jest zapisywana w makrach.'; CS: 'Funkce „%s“ se do maker neukládá.';
     FR: 'La fonction « %s » n’est pas enregistrée dans les macros.'; DE: 'Die Funktion „%s“ wird nicht in Makros gespeichert.'; IT: 'La funzione «%s» non viene salvata nelle macro.';
     ES: 'La función «%s» no se guarda en las macros.'; PT: 'A função «%s» não é guardada nas macros.'; AF: 'Die funksie "%s" word nie in makro''s gestoor nie.'),
    (EN: 'Recording has not been interrupted.'; PL: 'Nagrywanie nie zostało przerwane.'; CS: 'Nahrávání nebylo přerušeno.';
     FR: 'L’enregistrement n’a pas été interrompu.'; DE: 'Die Aufnahme wurde nicht unterbrochen.'; IT: 'La registrazione non è stata interrotta.';
     ES: 'La grabación no se ha interrumpido.'; PT: 'A gravação não foi interrompida.'; AF: 'Die opname is nie onderbreek nie.'),
    (EN: 'Maroon'; PL: 'Bordowy'; CS: 'Vínová';
     FR: 'Bordeaux'; DE: 'Weinrot'; IT: 'Bordo';
     ES: 'Granate'; PT: 'Bordô'; AF: 'Bordo'),
    (EN: 'Dark green'; PL: 'Ciemnozielony'; CS: 'Tmavě zelená';
     FR: 'Vert foncé'; DE: 'Dunkelgrün'; IT: 'Verde scuro';
     ES: 'Verde oscuro'; PT: 'Verde-escuro'; AF: 'Donkergroen'),
    (EN: 'Pear'; PL: 'Gruszkowy'; CS: 'Hrušková';
     FR: 'Vert poire'; DE: 'Birnengrün'; IT: 'Verde pera';
     ES: 'Verde pera'; PT: 'Verde-pera'; AF: 'Peergroen'),
    (EN: 'Inks:'; PL: 'Farby:'; CS: 'Barvy:';
     FR: 'Encres :'; DE: 'Farben:'; IT: 'Inchiostri:';
     ES: 'Tintas:'; PT: 'Tintas:'; AF: 'Ink:'),
    (EN: 'Two inks'; PL: 'Dwie farby'; CS: 'Dvě barvy';
     FR: 'Deux encres'; DE: 'Zwei Farben'; IT: 'Due inchiostri';
     ES: 'Dos tintas'; PT: 'Duas tintas'; AF: 'Twee inkte'),
    (EN: 'First ink'; PL: 'Pierwsza farba'; CS: 'První barva';
     FR: 'Première encre'; DE: 'Erste Farbe'; IT: 'Primo inchiostro';
     ES: 'Primera tinta'; PT: 'Primeira tinta'; AF: 'Eerste ink'),
    (EN: 'Second ink'; PL: 'Druga farba'; CS: 'Druhá barva';
     FR: 'Seconde encre'; DE: 'Zweite Farbe'; IT: 'Secondo inchiostro';
     ES: 'Segunda tinta'; PT: 'Segunda tinta'; AF: 'Tweede ink'),
    (EN: 'Olive'; PL: 'Oliwkowy'; CS: 'Olivová';
     FR: 'Vert olive'; DE: 'Olivgrün'; IT: 'Verde oliva';
     ES: 'Verde oliva'; PT: 'Verde-azeitona'; AF: 'Olyfgroen'),
    (EN: 'Light blue'; PL: 'Błękitny'; CS: 'Světle modrá';
     FR: 'Bleu clair'; DE: 'Hellblau'; IT: 'Azzurro';
     ES: 'Celeste'; PT: 'Azul-claro'; AF: 'Ligblou'),
    (EN: 'Old silver'; PL: 'Stare srebro'; CS: 'Staré stříbro';
     FR: 'Vieil argent'; DE: 'Altsilber'; IT: 'Argento antico';
     ES: 'Plata envejecida'; PT: 'Prata envelhecida'; AF: 'Ou silwer'),
    (EN: 'Silver'; PL: 'Srebro'; CS: 'Stříbro';
     FR: 'Argent'; DE: 'Silber'; IT: 'Argento';
     ES: 'Plata'; PT: 'Prata'; AF: 'Silwer'),
    (EN: 'Gold'; PL: 'Złoto'; CS: 'Zlato';
     FR: 'Or'; DE: 'Gold'; IT: 'Oro';
     ES: 'Oro'; PT: 'Ouro'; AF: 'Goud')
  );
  // END GENERATED TEXTABLE
type
  TControlTexts = record
    Caption: string;
    Hint: string;
  end;

  TI18nNotifier = class(TComponent)
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  end;
const
  // Log i18n_debug.log jest wyłączony domyślnie: per-aktywacja okna TranslateMenuItem
  // wykonywał ~140 zapisów dyskowych (jeden na item menu), co dawało opóźnienie menu
  // po zamknięciu dialogu. Włącz tylko do diagnostyki tłumaczeń.
  cI18nDebugLog = False;
var
  gLang: TLanguage = lgPolish;
  gIndex: TDictionary<string, Integer>;
  gMenuItemOriginals: TDictionary<TMenuItem, string>;
  gMenuItemHintOriginals: TDictionary<TMenuItem, string>;
  gControlOriginals: TDictionary<TControl, TControlTexts>;
  // jezyk ostatniego TranslateForm danej formy - TranslateForm tlumaczy
  // ponownie tylko po zmianie jezyka (2026-10-23, tlumaczenie juz w
  // TFotoForm.AfterConstruction; ponowne przy aktywacji przywracaloby napisy
  // z .dfm w miejsce ustawionych w funkcjach Show..., np. tytul Risografii v1)
  gFormLang: TDictionary<TControl, TLanguage>;
  gDebugPath: string = '';
  gNotifier: TI18nNotifier;

function T(const AEnglishText: string): string;
var
  Idx: Integer;
  Key: string;
  Found: Boolean;
begin
  Result := AEnglishText;
  if gIndex = nil then Exit;
  Key := AEnglishText;
  Found := gIndex.TryGetValue(Key, Idx);
  if not Found and (Length(Key) > 1) and (Key[Length(Key)] = ':') then
  begin
    Key := Copy(Key, 1, Length(Key) - 1);
    Found := gIndex.TryGetValue(Key, Idx);
  end;
  if not Found then
  begin
    Key := AEnglishText + ':';
    Found := gIndex.TryGetValue(Key, Idx);
  end;
  if not Found then Exit;
  case gLang of
    lgPolish:
      if TextTable[Idx].PL <> '' then Exit(TextTable[Idx].PL);
    lgEnglish:
      if TextTable[Idx].EN <> '' then Exit(TextTable[Idx].EN);
    lgGerman:
      if TextTable[Idx].DE <> '' then Exit(TextTable[Idx].DE);
    lgFrench:
      if TextTable[Idx].FR <> '' then Exit(TextTable[Idx].FR);
    lgSpanish:
      if TextTable[Idx].ES <> '' then Exit(TextTable[Idx].ES);
    lgItalian:
      if TextTable[Idx].IT <> '' then Exit(TextTable[Idx].IT);
    lgCzech:
      if TextTable[Idx].CS <> '' then Exit(TextTable[Idx].CS);
    lgPortuguese:
      if TextTable[Idx].PT <> '' then Exit(TextTable[Idx].PT);
    lgAfrikaans:
      if TextTable[Idx].AF <> '' then Exit(TextTable[Idx].AF);
  end;
end;

function TAllLanguages(const AEnglishText: string): TArray<string>;
var
  Idx, I: Integer;
  Key: string;
  Found: Boolean;
begin
  Result := [AEnglishText];
  if gIndex = nil then Exit;
  // to samo dopasowanie klucza co T() (tolerancja dwukropka na koncu)
  Key := AEnglishText;
  Found := gIndex.TryGetValue(Key, Idx);
  if not Found and (Length(Key) > 1) and (Key[Length(Key)] = ':') then
  begin
    Key := Copy(Key, 1, Length(Key) - 1);
    Found := gIndex.TryGetValue(Key, Idx);
  end;
  if not Found then
  begin
    Key := AEnglishText + ':';
    Found := gIndex.TryGetValue(Key, Idx);
  end;
  if not Found then Exit;
  Result := [TextTable[Idx].EN, TextTable[Idx].PL, TextTable[Idx].CS,
    TextTable[Idx].FR, TextTable[Idx].DE, TextTable[Idx].IT, TextTable[Idx].ES,
    TextTable[Idx].PT, TextTable[Idx].AF];
  for I := 0 to High(Result) do
    if Result[I] = '' then
      Result[I] := TextTable[Idx].EN;
end;

function CurrentLanguage: TLanguage;
begin
  Result := gLang;
end;

function LabelColon: string;
begin
  if gLang = lgFrench then
    Result := #$00A0': '
  else
    Result := ': ';
end;

function StripLabelColon(const S: string): string;
begin
  Result := Trim(S);
  if Result.EndsWith(':') then
    SetLength(Result, Length(Result) - 1);
  Result := Result.TrimRight([' ', #$00A0, #$202F]);
end;

function DetectLanguage: TLanguage;
var
  LID: Word;
  P: Word;
begin
  LID := GetUserDefaultUILanguage;
  P := LID and $3FF;
  case P of
    LANG_POLISH: Result := lgPolish;
    LANG_ENGLISH: Result := lgEnglish;
    LANG_GERMAN: Result := lgGerman;
    LANG_FRENCH: Result := lgFrench;
    LANG_SPANISH: Result := lgSpanish;
    LANG_ITALIAN: Result := lgItalian;
    LANG_CZECH: Result := lgCzech;
    LANG_PORTUGUESE: Result := lgPortuguese;
    LANG_AFRIKAANS: Result := lgAfrikaans;
  else
    Result := lgEnglish;
  end;
end;

function MenuLookupKey(const S: string): string;
var
  Stripped: string;
begin
  if gIndex.ContainsKey(S) then Exit(S);
  Stripped := StripHotkey(S);
  if gIndex.ContainsKey(Stripped) then Exit(Stripped);
  Result := S;
end;

procedure TI18nNotifier.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation = opRemove then
  begin
    if (gControlOriginals <> nil) and (AComponent is TControl) then
      gControlOriginals.Remove(TControl(AComponent));
    if (gFormLang <> nil) and (AComponent is TControl) then
      gFormLang.Remove(TControl(AComponent));
    if (gMenuItemOriginals <> nil) and (AComponent is TMenuItem) then
    begin
      gMenuItemOriginals.Remove(TMenuItem(AComponent));
      if gMenuItemHintOriginals <> nil then
        gMenuItemHintOriginals.Remove(TMenuItem(AComponent));
    end;
  end;
end;

procedure TranslateMenuItem(M: TMenuItem);
var
  I: Integer;
  Key: string;
begin
  if M.Caption <> '' then
  begin
    if not gMenuItemOriginals.TryGetValue(M, Key) then
    begin
      Key := MenuLookupKey(M.Caption);
      gMenuItemOriginals.Add(M, Key);
      M.FreeNotification(gNotifier);
    end;
    if cI18nDebugLog then
      try
        TFile.AppendAllText(gDebugPath,
          FormatDateTime('hh:nn:ss.zzz', Now) +
          '  ITEM cap=[' + M.Caption + '] key=[' + Key + '] T=[' + T(Key) + '] inIdx=' +
          BoolToStr(gIndex.ContainsKey(Key), True) + ' lang=' +
          IntToStr(Ord(gLang)) + sLineBreak);
      except
      end;
    M.Caption := T(Key);
  end;
  if M.Hint <> '' then
  begin
    if not gMenuItemHintOriginals.TryGetValue(M, Key) then
    begin
      Key := M.Hint;
      gMenuItemHintOriginals.Add(M, Key);
      M.FreeNotification(gNotifier);
    end;
    M.Hint := T(Key);
  end;
  for I := 0 to M.Count - 1 do
    TranslateMenuItem(M.Items[I]);
end;

procedure TranslateControlTree(W: TWinControl);
var
  I: Integer;
  C: TControl;
  N: string;
  Cur: string;
  Texts: TControlTexts;
  HasCaption: Boolean;
begin
  for I := 0 to W.ControlCount - 1 do
  begin
    C := W.Controls[I];
    if not gControlOriginals.TryGetValue(C, Texts) then
    begin
      HasCaption := GetPropInfo(C.ClassType, 'Caption') <> nil;
      Texts.Caption := '';
      if HasCaption then
        Texts.Caption := GetPropValue(C, 'Caption', False);
      Texts.Hint := C.Hint;
      gControlOriginals.Add(C, Texts);
      C.FreeNotification(gNotifier);
    end;
    if (Texts.Caption <> '') and (GetPropInfo(C.ClassType, 'Caption') <> nil) then
    begin
      N := T(Texts.Caption);
      Cur := GetPropValue(C, 'Caption', False);
      if N <> Cur then
        SetPropValue(C, 'Caption', N);
    end;
    if Texts.Hint <> '' then
      C.Hint := T(Texts.Hint);
    if C is TWinControl then
      TranslateControlTree(TWinControl(C));
  end;
end;

procedure TranslateForm(AForm: TForm);
var
  I, J: Integer;
  C: TComponent;
  SBar: TStatusBar;
  S, N: string;
  FormTexts: TControlTexts;
  L: TLanguage;
begin
  if AForm = nil then Exit;
  // Forma juz przetlumaczona w biezacym jezyku (TFotoForm.AfterConstruction):
  // bez ponownego - przywracaloby napisy z .dfm w miejsce ustawionych po
  // utworzeniu (tytul Risografii v1, okna znieksztalcen). Dotyczy kazdego
  // wywolujacego, takze TfrmMain.FormActiveChanged, ktory zastepuje
  // ActiveFormChanged ponizej. Po SetLanguage gLang jest inny - tlumaczy.
  if gFormLang.TryGetValue(AForm, L) and (L = gLang) then Exit;
  if not gControlOriginals.TryGetValue(AForm, FormTexts) then
  begin
    FormTexts.Caption := AForm.Caption;
    FormTexts.Hint := '';
    gControlOriginals.Add(AForm, FormTexts);
    AForm.FreeNotification(gNotifier);
  end;
  if FormTexts.Caption <> '' then
    AForm.Caption := T(FormTexts.Caption);
  gFormLang.AddOrSetValue(AForm, gLang);
  if AForm.Menu <> nil then
    for I := 0 to AForm.Menu.Items.Count - 1 do
      TranslateMenuItem(AForm.Menu.Items[I]);
  TranslateControlTree(AForm);
  for I := 0 to AForm.ComponentCount - 1 do
  begin
    C := AForm.Components[I];
    if C is TPopupMenu then
      for J := 0 to TPopupMenu(C).Items.Count - 1 do
        TranslateMenuItem(TPopupMenu(C).Items[J])
    else if C is TStatusBar then
    begin
      SBar := TStatusBar(C);
      for J := 0 to SBar.Panels.Count - 1 do
        if SBar.Panels[J].Text <> '' then
        begin
          S := SBar.Panels[J].Text;
          N := T(S);
          if N <> S then SBar.Panels[J].Text := N;
        end;
    end;
  end;
end;

procedure SetLanguage(ALang: TLanguage);
var
  I: Integer;
begin
  gLang := ALang;
  if cI18nDebugLog then
  begin
    gDebugPath := ExtractFilePath(ParamStr(0)) + 'i18n_debug.log';
    try
      TFile.AppendAllText(gDebugPath,
        FormatDateTime('hh:nn:ss.zzz', Now) +
        ' SetLanguage lang=' + IntToStr(Ord(ALang)) + ' forms=' +
        IntToStr(Screen.FormCount) +
        ' mainMenuAssigned=' + BoolToStr((Screen.FormCount > 0) and
          (Screen.Forms[0].Menu <> nil), True) + sLineBreak);
    except
    end;
  end;
  for I := 0 to Screen.FormCount - 1 do
  begin
    TranslateForm(Screen.Forms[I]);
    if Screen.Forms[I] is TFotoForm then
      TFotoForm(Screen.Forms[I]).RefitButtons;
  end;
end;

procedure TI18nEvents.ActiveFormChanged(Sender: TObject);
begin
  if Screen.ActiveForm <> nil then
  begin
    TranslateForm(Screen.ActiveForm);
    if Screen.ActiveForm is TFotoForm then
      TFotoForm(Screen.ActiveForm).RefitButtons;
  end;
end;

var
  I: Integer;
initialization
  gIndex := TDictionary<string, Integer>.Create;
  gMenuItemOriginals := TDictionary<TMenuItem, string>.Create;
  gMenuItemHintOriginals := TDictionary<TMenuItem, string>.Create;
  gControlOriginals := TDictionary<TControl, TControlTexts>.Create;
  gFormLang := TDictionary<TControl, TLanguage>.Create;
  gNotifier := TI18nNotifier.Create(nil);
  // świadomy wyciek: formy niszczone są dopiero po finalization tej jednostki
  {$WARN SYMBOL_PLATFORM OFF}
  RegisterExpectedMemoryLeak(gNotifier);
  {$WARN SYMBOL_PLATFORM ON}
  gI18nEvents := TI18nEvents.Create;
  Screen.OnActiveFormChange := gI18nEvents.ActiveFormChanged;
  for I := Low(TextTable) to High(TextTable) do
  begin
    if gIndex.ContainsKey(TextTable[I].EN) then
      gIndex[TextTable[I].EN] := I
    else
      gIndex.Add(TextTable[I].EN, I);
  end;

finalization
  gIndex.Free;
  gMenuItemOriginals.Free;
  gMenuItemOriginals := nil;
  gMenuItemHintOriginals.Free;
  gMenuItemHintOriginals := nil;
  gControlOriginals.Free;
  gControlOriginals := nil;
  gFormLang.Free;
  gFormLang := nil;
  // gNotifier celowo NIE jest zwalniany: formy (i ich kontrolki) żyją dłużej niż
  // ta sekcja finalization (Vcl.Forms kończy się później), a zniszczenie kontrolki
  // wywołuje Notification na gNotifier - zwolniony obiekt dałby AV przy wyjściu.
  // Słowniki wyzerowane na nil powyżej, więc strażnik w Notification je pominie.
  gI18nEvents.Free;

end.
