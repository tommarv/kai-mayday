package sk.marv.mayday;

import android.Manifest;
import android.app.*;
import android.content.*;
import android.content.pm.PackageManager;
import android.graphics.Color;
import android.os.*;
import android.speech.*;
import android.speech.tts.TextToSpeech;
import android.view.*;
import android.widget.*;
import java.util.*;

/** Diktát v telefóne: Mayday, hovor, koniec. Text sa pošle do Claude, ChatGPT alebo inej aplikácie až po ťuknutí. Nič sa neukladá. */
public class Okno extends Activity implements RecognitionListener {
    static final String DIKTUJ = "sk.marv.mayday.DIKTUJ";
    private EditText text; private TextView stav, sukromie; private Button hlavne, jazyk, agent, poslat; private boolean gpt; private ProgressBar mer;
    private SpeechRecognizer r; private TextToSpeech ust; private boolean pocuva, vTelefone, en; private String hotove = ""; private int ticho;
    private SharedPreferences nast;
    /** čo je hotové a ešte neuzavreté z tohto úseku */
    private String usek = "";

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b); nast = getSharedPreferences("nastavenia", MODE_PRIVATE); gpt = nast.getBoolean("gpt", false); en = nast.getBoolean("en", !Locale.getDefault().getLanguage().equals("sk") && !Locale.getDefault().getLanguage().equals("cs"));
        LinearLayout p = new LinearLayout(this); p.setOrientation(LinearLayout.VERTICAL); p.setPadding(d(20), d(20), d(20), d(20)); p.setBackgroundColor(0xFF080B10);
        ScrollView sv = new ScrollView(this); sv.setFillViewport(true); sv.setBackgroundColor(0xFF080B10); sv.addView(p); sv.setOnApplyWindowInsetsListener((v, w) -> { if (Build.VERSION.SDK_INT >= 30) { android.graphics.Insets i = w.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.ime() | WindowInsets.Type.displayCutout()); v.setPadding(i.left, i.top, i.right, i.bottom); } else v.setPadding(0, w.getSystemWindowInsetTop(), 0, w.getSystemWindowInsetBottom()); return w; });
        LinearLayout h = riadok(p); TextView n = napis(h, "KAI Mayday", 22, 0xFFF4F6FF); n.setLayoutParams(new LinearLayout.LayoutParams(0, -2, 1)); n.setTypeface(null, android.graphics.Typeface.BOLD);
        jazyk = tlacidlo(h, 0, v -> { zastav(); en = !en; nast.edit().putBoolean("en", en).apply(); popis(); });
        LinearLayout k = riadok(p); agent = tlacidlo(k, 0, v -> vyber()); siroke(agent);
        stav = napis(p, "", 18, 0xFFF4F6FF); stav.setAccessibilityLiveRegion(View.ACCESSIBILITY_LIVE_REGION_POLITE); mer = new ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal); mer.setMax(100); p.addView(mer);
        text = new EditText(this); text.setHint(R.string.text); text.setTextColor(0xFFF4F6FF); text.setHintTextColor(0xFFA3ABBD); text.setTextSize(20); text.setGravity(Gravity.TOP); text.setMinHeight(d(140)); text.setMaxLines(12); text.setBackgroundResource(R.drawable.tlacidlo); text.setPadding(d(16), d(16), d(16), d(16)); if (b != null) text.setText(b.getString("text", ""));
        LinearLayout.LayoutParams t = new LinearLayout.LayoutParams(-1, 0, 1); t.topMargin = d(10); p.addView(text, t);
        hlavne = tlacidlo(p, R.string.zacni, v -> { if (pocuva) skonci(); else zacni(); }); hlavne.setBackgroundResource(R.drawable.hlavne); hlavne.setTextColor(0xFF080B10); hlavne.setTextSize(24); hlavne.setMinHeight(d(84)); ((LinearLayout.LayoutParams) hlavne.getLayoutParams()).width = -1;
        LinearLayout a = riadok(p); poslat = tlacidlo(a, 0, v -> posli(gpt ? "com.openai.chatgpt" : "com.anthropic.claude", meno())); siroke(poslat);
        LinearLayout c = riadok(p); siroke(tlacidlo(c, R.string.kopirovat, v -> kopiruj())); siroke(tlacidlo(c, R.string.zdielat, v -> posli(null, ""))); LinearLayout e = riadok(p); siroke(tlacidlo(e, R.string.precitat, v -> citaj())); siroke(tlacidlo(e, R.string.vymazat, v -> { zastav(); text.setText(""); }));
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
    private void popis() { agent.setText(getString(R.string.agent, meno())); poslat.setText(getString(R.string.posli, meno())); jazyk.setText(en ? R.string.recen : R.string.rec); sukromie.setText(pocuva ? (vTelefone ? R.string.vtelefone : R.string.vsluzbe) : R.string.pridaj); }

    @Override protected void onNewIntent(Intent i) { super.onNewIntent(i); if (i != null && DIKTUJ.equals(i.getAction())) { i.setAction(Intent.ACTION_MAIN); getWindow().getDecorView().post(() -> { if (!pocuva) zacni(); }); } }
    @Override protected void onSaveInstanceState(Bundle b) { super.onSaveInstanceState(b); b.putString("text", text.getText().toString()); }
    @Override protected void onPause() { super.onPause(); if (pocuva) skonci(); if (ust != null) ust.stop(); }      // na pozadí sa nepočúva
    @Override protected void onDestroy() { super.onDestroy(); zahod(); if (ust != null) ust.shutdown(); }

    private void zacni() {
        if (ust != null) ust.stop();
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) { requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1); return; }
        if (Build.VERSION.SDK_INT >= 33 && SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) {
            SpeechRecognizer s = SpeechRecognizer.createOnDeviceSpeechRecognizer(this);
            s.checkRecognitionSupport(ziadost(), getMainExecutor(), new RecognitionSupportCallback() {
                @Override public void onSupportResult(RecognitionSupport p) { boolean je = false; for (String j : p.getInstalledOnDeviceLanguages()) je |= j.toLowerCase(Locale.ROOT).startsWith(en ? "en" : "sk"); if (je) spusti(s, true); else { s.destroy(); sluzba(); } }
                @Override public void onError(int k) { s.destroy(); sluzba(); } });
        } else sluzba();
    }
    /** služba mimo telefónu iba so súhlasom */
    private void sluzba() {
        if (isFinishing() || isDestroyed()) return;
        if (!SpeechRecognizer.isRecognitionAvailable(this)) { stav.setText(R.string.bezreci); return; }
        if (nast.getBoolean("sluzba", false)) { spusti(SpeechRecognizer.createSpeechRecognizer(this), false); return; }
        new AlertDialog.Builder(this).setTitle(R.string.otazka).setMessage(R.string.otazka2).setNegativeButton(R.string.nie, (a, b) -> stav.setText(R.string.bezbalika)).setPositiveButton(R.string.ano, (a, b) -> { nast.edit().putBoolean("sluzba", true).apply(); spusti(SpeechRecognizer.createSpeechRecognizer(this), false); }).show();
    }
    @Override public void onRequestPermissionsResult(int k, String[] p, int[] v) { if (v.length > 0 && v[0] == PackageManager.PERMISSION_GRANTED) zacni(); else stav.setText(R.string.mikrofon); }
    private Intent ziadost() {
        return new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM).putExtra(RecognizerIntent.EXTRA_LANGUAGE, en ? "en-US" : "sk-SK").putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true).putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true);
    }
    private void spusti(SpeechRecognizer s, boolean tu) { zahod(); r = s; vTelefone = tu; pocuva = true; ticho = 0; usek = ""; hotove = text.getText().toString().trim(); r.setRecognitionListener(this); r.startListening(ziadost()); stav.setText(R.string.pocuvam); hlavne.setText(R.string.hotovo); popis(); getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON); }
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
    private void dalej() { SpeechRecognizer s = r; text.postDelayed(() -> { if (pocuva && r == s && s != null) s.startListening(ziadost()); }, 150); }
    @Override public void onError(int k) {
        if (!pocuva) return;
        if (!usek.isEmpty()) { Bundle b = new Bundle(); b.putStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION, new ArrayList<>(List.of(usek))); onResults(b); return; }
        if ((k == SpeechRecognizer.ERROR_NO_MATCH || k == SpeechRecognizer.ERROR_SPEECH_TIMEOUT || k == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) && ++ticho < 6) { dalej(); return; }
        skonci(); if (k == 12 || k == 13) stav.setText(R.string.bezbalika); else if (ticho == 0) stav.setText(getString(R.string.chyba, k));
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
    private void povedz(String t) { if (ust.setLanguage(en ? Locale.US : new Locale("sk", "SK")) < 0) { stav.setText(R.string.bezhlasu); return; } ust.speak(t, TextToSpeech.QUEUE_FLUSH, null, "mayday"); }
}
