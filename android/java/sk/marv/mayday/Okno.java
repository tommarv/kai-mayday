package sk.marv.mayday;

import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.*;
import android.speech.*;
import android.speech.tts.TextToSpeech;
import android.speech.tts.Voice;
import android.view.*;
import android.widget.*;
import java.util.*;

/** Diktát v telefóne: Mayday, hovor, koniec. Text sa pošle do Claude, ChatGPT alebo inej aplikácie až po ťuknutí. Ukladajú sa iba voľby, dni dema a licenčný kľúč. */
public class Okno extends Activity implements RecognitionListener {
    static final String DIKTUJ = "sk.marv.mayday.DIKTUJ";
    private EditText text; private TextView stav, sukromie; private Button hlavne, jazyk, agent, poslat, licencia; private boolean gpt; private ProgressBar mer;
    private SpeechRecognizer r; private TextToSpeech ust; private boolean pocuva, vpredu, zistuje, en; private String znacka = "sk-SK"; private String hotove = ""; private int ticho;
    private SharedPreferences nast;
    /** čo je hotové a ešte neuzavreté z tohto úseku */
    private String usek = "";

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b); nast = getSharedPreferences("nastavenia", MODE_PRIVATE); gpt = nast.getBoolean("gpt", false); nast.edit().remove("sluzba").apply(); en = nast.getBoolean("en", !Locale.getDefault().getLanguage().equals("sk") && !Locale.getDefault().getLanguage().equals("cs"));
        LinearLayout p = new LinearLayout(this); p.setOrientation(LinearLayout.VERTICAL); p.setPadding(d(20), d(20), d(20), d(20)); p.setBackgroundColor(0xFF080B10);
        ScrollView sv = new ScrollView(this); sv.setFillViewport(true); sv.setBackgroundColor(0xFF080B10); sv.addView(p); sv.setOnApplyWindowInsetsListener((v, w) -> { if (Build.VERSION.SDK_INT >= 30) { android.graphics.Insets i = w.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.ime() | WindowInsets.Type.displayCutout()); v.setPadding(i.left, i.top, i.right, i.bottom); } else v.setPadding(0, w.getSystemWindowInsetTop(), 0, w.getSystemWindowInsetBottom()); return w; });
        LinearLayout h = riadok(p); TextView n = napis(h, "KAI Mayday", 22, 0xFFF4F6FF); n.setLayoutParams(new LinearLayout.LayoutParams(0, -2, 1)); n.setTypeface(null, android.graphics.Typeface.BOLD);
        jazyk = tlacidlo(h, 0, v -> { zastav(); stav.setText(R.string.pripraveny); en = !en; nast.edit().putBoolean("en", en).apply(); popis(); });
        LinearLayout k = riadok(p); agent = tlacidlo(k, 0, v -> vyber()); siroke(agent);
        stav = napis(p, "", 18, 0xFFF4F6FF); stav.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE); mer = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal); mer.setMax(100); p.addView(mer);
        text = new EditText(this); text.setHint(R.string.text); text.setTextColor(0xFFF4F6FF); text.setHintTextColor(0xFFA3ABBD); text.setTextSize(20); text.setGravity(Gravity.TOP); text.setMinHeight(d(140)); text.setMaxLines(12); text.setBackgroundResource(R.drawable.tlacidlo); text.setPadding(d(16), d(16), d(16), d(16)); if (b != null) text.setText(b.getString("text", ""));
        LinearLayout.LayoutParams t = new LinearLayout.LayoutParams(-1, 0, 1); t.topMargin = d(10); p.addView(text, t);
        hlavne = tlacidlo(p, R.string.zacni, v -> { if (pocuva) skonci(); else zacni(); }); hlavne.setBackgroundResource(R.drawable.hlavne); hlavne.setTextColor(0xFF080B10); hlavne.setTextSize(24); hlavne.setMinHeight(d(84)); ((LinearLayout.LayoutParams) hlavne.getLayoutParams()).width = -1;
        LinearLayout a = riadok(p); poslat = tlacidlo(a, 0, v -> posli(gpt ? "com.openai.chatgpt" : "com.anthropic.claude", meno())); siroke(poslat);
        LinearLayout c = riadok(p); siroke(tlacidlo(c, R.string.kopirovat, v -> kopiruj())); siroke(tlacidlo(c, R.string.zdielat, v -> posli(null, ""))); LinearLayout e = riadok(p); siroke(tlacidlo(e, R.string.precitat, v -> citaj())); siroke(tlacidlo(e, R.string.vymazat, v -> { zastav(); text.setText(""); }));
        licencia = tlacidlo(p, 0, v -> okienko()); ((LinearLayout.LayoutParams) licencia.getLayoutParams()).width = -1;
        sukromie = napis(p, "", 13, 0xFFA3ABBD); setContentView(sv); stav.setText(R.string.pripraveny); popis(); if (b == null) onNewIntent(getIntent());
    }
    private int d(int x) { return Math.round(x * getResources().getDisplayMetrics().density); }
    private LinearLayout riadok(LinearLayout p) { LinearLayout r = new LinearLayout(this); r.setBaselineAligned(false); p.addView(r, new LinearLayout.LayoutParams(-1, -2)); return r; }
    private TextView napis(LinearLayout p, String s, int v, int f) { TextView t = new TextView(this); t.setText(s); t.setTextSize(v); t.setTextColor(f); t.setPadding(0, d(8), 0, d(4)); p.addView(t); return t; }
    private Button tlacidlo(LinearLayout p, int s, View.OnClickListener k) { Button b = new Button(this); if (s != 0) b.setText(s); b.setAllCaps(false); b.setTextColor(Color.WHITE); b.setTextSize(16); b.setStateListAnimator(null); b.setBackgroundResource(R.drawable.tlacidlo); b.setMinHeight(d(52)); b.setPadding(d(12), 0, d(12), 0); b.setOnClickListener(k); LinearLayout.LayoutParams l = new LinearLayout.LayoutParams(-2, -2); l.topMargin = d(8); p.addView(b, l); return b; }
    private void siroke(Button b) { LinearLayout.LayoutParams l = (LinearLayout.LayoutParams) b.getLayoutParams(); l.width = 0; l.weight = 1; l.setMarginEnd(d(6)); }
    private String meno() { return gpt ? "ChatGPT" : "Claude"; }
    /** komu ide text; voľba sa pamätá */
    private void vyber() {
        new AlertDialog.Builder(this).setTitle(R.string.komu).setSingleChoiceItems(new String[]{"Claude", "ChatGPT"}, gpt ? 1 : 0, (o, i) -> { gpt = i == 1; nast.edit().putBoolean("gpt", gpt).apply(); popis(); o.dismiss(); }).show();
    }
    private void popis() { agent.setText(getString(R.string.agent, meno())); poslat.setText(getString(R.string.posli, meno())); jazyk.setText(en ? R.string.recen : R.string.rec); sukromie.setText(pocuva ? R.string.vtelefone : R.string.pridaj); }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); if (i != null && Intent.ACTION_VIEW.equals(i.getAction()) && i.getData() != null && i.getData().getFragment() != null) { prisla = i.getData().getFragment(); i.setAction(Intent.ACTION_MAIN); if (licOkno != null) licOkno.dismiss(); getWindow().getDecorView().post(this::okienko); } if (i != null && DIKTUJ.equals(i.getAction())) { i.setAction(Intent.ACTION_MAIN); getWindow().getDecorView().post(() -> { if (!pocuva) zacni(); }); } }
    @Override protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); b.putString("text", text.getText().toString()); }
    @Override protected void onResume() { super.onResume(); vpredu = true; demo(); }
    @Override protected void onPause() { super.onPause(); vpredu = false; if (pocuva) skonci(); if (ust != null) ust.stop(); }      // na pozadí sa nepočúva
    @Override protected void onDestroy() { super.onDestroy(); zahod(); if (stahovac != null) stahovac.destroy(); if (ust != null) ust.shutdown(); if (licOkno != null) licOkno.dismiss(); }

    /** Reč prepisuje iba telefón. Keď to nevie, mikrofón sa nezapne; náhradná cesta cez cudziu službu tu zámerne nie je. */
    private void zacni() {
        if (ust != null) ust.stop();
        if (!demo().smie) { stav.setText(licencia.getText()); okienko(); return; }      // iba začiatok: rozpísaný diktát sa vždy dokončí a text ostáva
        if (Build.VERSION.SDK_INT < Jazyk.OD || !SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) { ohlas(Jazyk.bezPrepisu(Build.VERSION.SDK_INT)); return; }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) { requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1); return; }
        if (zistuje) return; zistuje = true; final boolean e = en; final boolean[] hotovo = {false}; SpeechRecognizer s = SpeechRecognizer.createOnDeviceSpeechRecognizer(this); stav.setText(R.string.zistujem);
        // keď sa služba v telefóne nedá spustiť, Android nemusí odpovedať vôbec
        text.postDelayed(() -> { if (hotovo[0]) return; hotovo[0] = true; zistuje = false; s.destroy(); if (!isDestroyed()) ohlas(Jazyk.bezPrepisu(Build.VERSION.SDK_INT)); }, 5000);
        s.checkRecognitionSupport(ziadost(Jazyk.chcem(e)), getMainExecutor(), new RecognitionSupportCallback() {
            @Override public void onSupportResult(RecognitionSupport p) {
                if (hotovo[0]) return; hotovo[0] = true; zistuje = false; if (isFinishing() || isDestroyed() || !vpredu || e != en) { s.destroy(); if (!isDestroyed()) stav.setText(R.string.pripraveny); return; }
                Jazyk j = Jazyk.zisti(e, p.getInstalledOnDeviceLanguages(), p.getPendingOnDeviceLanguages(), p.getSupportedOnDeviceLanguages());
                if (j.co == Jazyk.Co.PREPISUJ) { znacka = j.znacka; spusti(s); } else if (j.co == Jazyk.Co.STIAHNI) ponukni(s, j.znacka); else { s.destroy(); ohlas(j); }
            }
            @Override public void onError(int k) { if (hotovo[0]) return; hotovo[0] = true; zistuje = false; s.destroy(); if (!isDestroyed()) ohlas(Jazyk.bezPrepisu(Build.VERSION.SDK_INT)); } });
    }
    // demo a licencia: všetko v telefóne, nič sa neposiela
    private static int den() { return (int) (java.time.LocalDate.now().toEpochDay() - 20454); }
    private static int den(long ms) { return (int) (java.time.Instant.ofEpochMilli(ms).atZone(java.time.ZoneId.systemDefault()).toLocalDate().toEpochDay() - 20454); }
    private String kod() { try { return Licencia.kodZariadenia(android.provider.Settings.Secure.getString(getContentResolver(), android.provider.Settings.Secure.ANDROID_ID)); } catch (java.security.GeneralSecurityException | RuntimeException e) { return ""; } }
    private byte[] verejny() { try (java.io.InputStream i = getAssets().open("verejny.hex")) { byte[] b = new byte[400]; int n = i.read(b); return Demo.verejny(new String(b, 0, Math.max(0, n), java.nio.charset.StandardCharsets.US_ASCII)); } catch (java.io.IOException e) { return null; } }
    private Demo demo() {
        int dnes = den(), ak = -1; try { ak = den(getPackageManager().getPackageInfo(getPackageName(), 0).lastUpdateTime); } catch (PackageManager.NameNotFoundException e) { /* ostane uložený záznam */ }
        int[] z = Demo.zaznam(nast.getInt("zac", -1), nast.getInt("posl", -1), ak, dnes), r = {0}; if (Demo.zapis(z) && (z[0] != nast.getInt("zac", -1) || z[1] != nast.getInt("posl", -1))) nast.edit().putInt("zac", z[0]).putInt("posl", z[1]).apply();
        byte[] v = verejny(); String k = nast.getString("kluc", ""); Demo d = Demo.stav(z, v == null || k.isEmpty() ? Licencia.Stav.neplatny : Licencia.over(k, kod(), v, dnes, r), r[0], dnes);
        licencia.setText(veta(d)); licencia.setTextColor(d.upozorni ? 0xFFFFC266 : Color.WHITE); return d;
    }
    private String datum(int d) { return java.time.format.DateTimeFormatter.ofLocalizedDate(java.time.format.FormatStyle.LONG).withLocale(getResources().getConfiguration().getLocales().get(0)).format(java.time.LocalDate.ofEpochDay(d + 20454L)); }
    private String veta(Demo d) { return d.co == Demo.Co.PLATI ? getString(d.upozorni ? R.string.lic_konci : R.string.lic_plati, datum(d.doDna)) : d.co == Demo.Co.DEMO ? getString(R.string.lic_demo, d.dni) : d.co == Demo.Co.SKONCILA ? getString(R.string.lic_skoncila, datum(d.doDna)) : getString(R.string.lic_demokoniec); }
    private AlertDialog licOkno; private String prisla;      // licencia, ktorú vrátila stránka marvtechnologies.sk
    private void okienko() {
        if (licOkno != null && licOkno.isShowing()) return; if (pocuva) skonci(); String kod = kod(); byte[] v = verejny(); LinearLayout p = new LinearLayout(this); p.setOrientation(LinearLayout.VERTICAL); p.setPadding(d(20), d(8), d(20), d(8)); p.setBackgroundColor(0xFF080B10);
        TextView s = napis(p, veta(demo()), 17, 0xFFF4F6FF); napis(p, getString(R.string.lic_kod), 14, 0xFFA3ABBD); TextView k = napis(p, kod, 18, 0xFFF4F6FF); k.setTypeface(android.graphics.Typeface.MONOSPACE); k.setTextIsSelectable(true);
        tlacidlo(p, R.string.lic_kopiruj, x -> { getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("KAI Mayday", kod)); s.setText(R.string.skopirovane); });
        tlacidlo(p, v == null ? R.string.lic_napis : R.string.lic_kup, x -> { try { startActivity(new Intent(Intent.ACTION_SENDTO, android.net.Uri.parse("mailto:info@marvtechnologies.sk?subject=" + android.net.Uri.encode(getString(R.string.lic_predmet)) + "&body=" + android.net.Uri.encode(getString(R.string.lic_mail, kod))))); } catch (ActivityNotFoundException e) { s.setText(R.string.lic_niemail); } }); tlacidlo(p, R.string.lic_podm, x -> { try { startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(getString(R.string.lic_url)))); } catch (ActivityNotFoundException e) { s.setText(R.string.lic_url); } }); napis(p, getString(R.string.lic_mail2), 13, 0xFFA3ABBD);
        if (v != null) {
            EditText e = new EditText(this); e.setHint("KAI-…"); e.setContentDescription(getString(R.string.lic_kluc)); e.setTextColor(0xFFF4F6FF); e.setHintTextColor(0xFFA3ABBD); e.setInputType(android.text.InputType.TYPE_CLASS_TEXT | android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD); e.setBackgroundResource(R.drawable.tlacidlo); e.setPadding(d(12), d(12), d(12), d(12)); LinearLayout.LayoutParams l = new LinearLayout.LayoutParams(-1, -2); l.topMargin = d(12); p.addView(e, l);
            tlacidlo(p, R.string.lic_vloz, x -> { String t = e.getText().toString().trim(), ku = Licencia.kupeny(t); if (ku != null) { try { startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(getString(R.string.lic_aktivuj) + "#kod=" + kod + "&kluc=" + ku))); s.setText(R.string.lic_over); } catch (ActivityNotFoundException x2) { s.setText(R.string.lic_aktivuj); } return; } int[] n = {0}, m = {0}; Licencia.Stav q = Licencia.over(t, kod, v, den(), n), o = Licencia.over(nast.getString("kluc", ""), kod, v, den(), m); if (q == Licencia.Stav.plati) { if (Demo.vymen(o, m[0], q, n[0])) nast.edit().putString("kluc", t).apply(); s.setText(veta(demo())); stav.setText(R.string.pripraveny); } else s.setText(q == Licencia.Stav.ine_zariadenie ? R.string.lic_ine : q == Licencia.Stav.skoncila ? R.string.lic_stary : R.string.lic_zly); });
            napis(p, getString(R.string.lic_raz), 13, 0xFFA3ABBD); if (prisla != null) e.setText(prisla); prisla = null;
        } else napis(p, getString(R.string.lic_nie), 14, 0xFFA3ABBD);
        ScrollView o = new ScrollView(this); o.addView(p); licOkno = new AlertDialog.Builder(this).setTitle(R.string.lic).setView(o).setNegativeButton(R.string.lic_zavri, null).show();
    }
    private void ohlas(Jazyk j) { stav.setText(j.co == Jazyk.Co.STARY ? R.string.stary : j.co == Jazyk.Co.STAHUJE_SA ? R.string.stahuje : R.string.bezreci); }
    private SpeechRecognizer stahovac;
    /** jazyk stiahne sám telefón, aplikácia na internet nemá prístup */
    private void ponukni(SpeechRecognizer s, String z) {
        stav.setText(R.string.treba);
        new AlertDialog.Builder(this).setTitle(R.string.stiahnut).setMessage(R.string.stiahnut2).setOnCancelListener(o -> s.destroy()).setNegativeButton(R.string.nie, (a, b) -> s.destroy()).setPositiveButton(R.string.ano, (a, b) -> {
            if (stahovac != null) stahovac.destroy(); stahovac = s; stav.setText(R.string.stahuje);
            if (Build.VERSION.SDK_INT < 34) { s.triggerModelDownload(ziadost(z)); return; }      // Android 13 priebeh nehlási, zistí sa pri ďalšom ťuknutí
            s.triggerModelDownload(ziadost(z), getMainExecutor(), new ModelDownloadListener() {
                @Override public void onProgress(int k) { if (!pocuva) stav.setText(getString(R.string.stahuje2, k)); }
                @Override public void onSuccess() { if (!pocuva) stav.setText(R.string.stiahnute); }
                @Override public void onScheduled() { if (!pocuva) stav.setText(R.string.stahuje); }
                @Override public void onError(int k) { if (!pocuva) stav.setText(R.string.nestiahlo); } });
        }).show();
    }
    @Override public void onRequestPermissionsResult(int k, String[] p, int[] v) { if (v.length > 0 && v[0] == PackageManager.PERMISSION_GRANTED) zacni(); else stav.setText(R.string.mikrofon); }
    private Intent ziadost(String z) {
        return new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE, z).putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true).putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true);
    }
    private void spusti(SpeechRecognizer s) { zahod(); r = s; pocuva = true; ticho = 0; usek = ""; hotove = text.getText().toString().trim(); r.setRecognitionListener(this); r.startListening(ziadost(znacka)); stav.setText(R.string.pocuvam); hlavne.setText(R.string.hotovo); popis(); getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); }
    private void zahod() { if (r != null) { r.setRecognitionListener(null); r.destroy(); r = null; } }
    private void zastav() { pocuva = false; zahod(); mer.setProgress(0); hlavne.setText(R.string.zacni); getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); popis(); }
    private void skonci() { zastav(); String t = text.getText().toString().trim(), k = t.isEmpty() ? null : Slova.predKoncom(t, en); if (k != null) text.setText(k); text.setSelection(text.length()); stav.setText(text.length() > 0 ? R.string.skontroluj : R.string.pripraveny); }
    private void ukaz(String t) { text.setText((hotove + " " + (hotove.isEmpty() ? Slova.poMayday(t) : t)).trim()); text.setSelection(text.length()); }
    private static String prvy(Bundle b) { ArrayList<String> a = b == null ? null : b.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION); return a == null || a.isEmpty() ? "" : a.get(0).trim(); }

    @Override public void onPartialResults(Bundle b) { String t = prvy(b); if (pocuva && !t.isEmpty()) { usek = t; ukaz(t); } }
    /** služba sa po odmlke sama skončí; kým nezaznie „koniec“, počúva sa ďalej */
    @Override public void onResults(Bundle b) {
        if (!pocuva) return; String t = prvy(b); if (t.isEmpty()) t = usek; usek = ""; if (!t.isEmpty()) { ticho = 0; ukaz(t); }
        if (!t.isEmpty() && Slova.predKoncom(t, en) != null) { skonci(); return; }
        hotove = text.getText().toString().trim(); dalej();
    }
    /** krátka prestávka, inak služba hlási, že je zaneprázdnená */
    private void dalej() { SpeechRecognizer s = r; text.postDelayed(() -> { if (pocuva && r == s && s != null) s.startListening(ziadost(znacka)); }, 150); }
    @Override public void onError(int k) {
        if (!pocuva) return;
        if (!usek.isEmpty()) { Bundle b = new Bundle(); b.putStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION, new ArrayList<>(List.of(usek))); onResults(b); return; }
        if ((k == SpeechRecognizer.ERROR_NO_MATCH || k == SpeechRecognizer.ERROR_SPEECH_TIMEOUT || k == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) && ++ticho < 6) { dalej(); return; }
        skonci(); if (k == 12 || k == 13) stav.setText(R.string.bezreci); else if (ticho == 0) stav.setText(getString(R.string.chyba, k));
    }
    @Override public void onRmsChanged(float v) { mer.setProgress(Math.max(0, Math.min(100, Math.round((v + 2) * 8)))); }
    @Override public void onReadyForSpeech(Bundle b) {} @Override public void onBeginningOfSpeech() {} @Override public void onBufferReceived(byte[] b) {} @Override public void onEndOfSpeech() {} @Override public void onEvent(int t, Bundle b) {}

    private String hotovyText() { if (pocuva) skonci(); String t = text.getText().toString().trim(); if (t.isEmpty()) stav.setText(R.string.prazdne); return t; }
    private void kopiruj() { String t = hotovyText(); if (t.isEmpty()) return; getSystemService(ClipboardManager.class).setPrimaryClip(ClipData.newPlainText("KAI Mayday", t)); stav.setText(R.string.skopirovane); }
    private void posli(String balik, String meno) {
        String t = hotovyText(); if (t.isEmpty()) return; Intent i = new Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, t);
        try { startActivity(balik == null ? Intent.createChooser(i, null) : i.setPackage(balik)); } catch (ActivityNotFoundException e) { stav.setText(getString(R.string.niet, meno)); }
    }
    private void citaj() {
        String t = hotovyText(); if (t.isEmpty()) return;
        if (ust == null) ust = new TextToSpeech(this, v -> { if (v == TextToSpeech.SUCCESS) povedz(t); else stav.setText(R.string.bezhlasu); }); else povedz(t);
    }
    /** iba hlas uložený v telefóne, text sa na čítanie nikam neposiela */
    private void povedz(String t) {
        Locale l = en ? Locale.US : new Locale("sk", "SK"); Voice h = ust.setLanguage(l) < 0 ? null : ust.getVoice();
        if (h == null || h.isNetworkConnectionRequired()) { h = null; Set<Voice> v = ust.getVoices(); if (v != null) for (Voice x : v) if (!x.isNetworkConnectionRequired() && x.getLocale().getLanguage().equals(l.getLanguage()) && !x.getFeatures().contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)) { h = x; break; } }
        if (h == null || ust.setVoice(h) != TextToSpeech.SUCCESS) { stav.setText(R.string.bezhlasu); return; } ust.speak(t, TextToSpeech.QUEUE_FLUSH, null, "mayday");
    }
}
