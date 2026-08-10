# JAIDE — Kód DeepWiki


Ez a dokumentum a wyatt repó teljes forráskód-áttekintése magyar nyelven. A repó a jaide rendszer kódját tartalmazza. A dokumentum hat fejezetre oszlik, minden fejezet a forráskódra hivatkozik.

<details><summary>Relevant source files</summary>


- build.zig
- build.zig.zon
- replit.nix
- src/build.zig
- src/_bench_deps.zig
- src/core/types.zig
- src/core/tensor.zig
- src/core/memory.zig
- src/core/io.zig
- src/core/model_io.zig
- src/core/learned_embedding.zig
- src/processor/rsf.zig
- src/processor/oftb.zig
- src/tokenizer/mgt.zig
- src/index/ssi.zig
- src/ranker/ranker.zig
- src/optimizer/sfd.zig
- src/api/inference_server.zig
- src/inference_server_main.zig
- src/main_distributed_futhark.zig
- src/core_relational/mod.zig
- src/core_relational/nsir_core.zig
- src/core_relational/quantum_logic.zig
- src/core_relational/z_runtime.zig
- src/core_relational/chaos_core.zig
- src/core_relational/r_gpu.zig
- src/core_relational/esso_optimizer.zig
- src/core_relational/crev_pipeline.zig
- src/core_relational/fnds.zig
- src/core_relational/temporal_graph.zig
- src/core_relational/vpu.zig
- src/core_relational/reasoning_orchestrator.zig
- src/core_relational/surprise_memory.zig
- src/core_relational/security_proofs.zig
- src/core_relational/formal_verification.zig
- src/core_relational/type_theory.zig
- src/core_relational/quantum_hardware.zig
- src/core_relational/ibm_quantum.zig
- src/core_relational/quantum_task_adapter.zig
- src/core_relational/c_api.zig
- src/core_relational/safety.zig
- src/core_relational/signal_propagation.zig
- src/core_relational/verified_inference_engine.zig
- src/core_relational/zk_verification.zig
- src/core_relational/dataset_obfuscation.zig
- src/hw/accel/accel_interface.zig
- src/hw/accel/cuda_bindings.zig
- src/hw/accel/fractal_lpu.zig
- src/hw/accel/futhark_bindings.zig
- src/hw/accel/futhark_kernels.fut
- src/hw/accel/main.fut
- src/distributed/distributed_trainer_futhark.zig
- src/distributed/gpu_coordinator.zig
- src/distributed/modal_gpu.zig
- src/distributed/nccl_bindings.zig
- src/verification/oftb.lean
- src/zk/inference_trace.circom
- scripts/modal_status_bench.py
- scripts/setup_modal_token.sh
- scripts/upload_vocab.py
</details>

# Áttekintés és építészet

## A repó és a szoftver

A repó neve wyatt, a benne lévő szoftver neve jaide. A build.zig.zon a nevet, a fingerprintet,
a 40.0.0 verziót és a 0.14.1 minimális Zig verziót adja meg. A dependencies mező üres, vagyis a
rendszer nem hivatkozik külső ML könyvtárra. Az egyetlen külső kód a Futhark oldalon a
diku-dk sorts 0.6.1 csomag, amelyet a futhark.pkg ír elő, és amelyet a futhark_kernels.fut topk
entry függvénye használ a radix rendezéshez.

## A build szerkezete

A build.zig két futtathatót definiál. Az jaide-inference-server belépési pontja az
inference_server_main.zig, az jaide-distributed-futhark belépési pontja a main_distributed_futhark.zig.
A gpu kapcsoló a CUDA könyvtárat építi be, a zk kapcsoló a circom parancsot futtatja, a verify
kapcsoló a lake build parancsot, a rtl kapcsoló a ghc fordítót. A CPU oldal a futhark_kernels.fut
fájlból generál C könyvtárat, a GPU oldal a main.fut fájlból generál CUDA könyvtárat. A build_options
négy logikai értéket injektál a modulokba. A teszt targetek a test-all gyűjtő alatt futnak, a
benchmark target neve bench.

## A rendszer rétegei

A core mappa a típusokat, a tenzort, a memóriát, az IO-t, a modellformátumot és az embeddinget
tartalmazza. A processor mappa az RSF és az OFTB modult adja. A tokenizer, az index, a ranker és
az optimizer mappák a MGT, az SSI, a Ranker és az SFD típusokat. A core_relational mappa huszonöt
almodult tartalmaz, a mod.zig ezeket exportálja. A hw mappa a Futhark és CUDA kötéseket, a
distributed mappa az elosztott tanítás kódját. A verification mappa a Lean bizonyítást, a zk mappa
a Circom áramkört tartalmazza.

## Az adatfolyam

```mermaid
graph TD
    A[Szöveg] --> B[MGT tokenizáló]
    B --> C[LearnedEmbedding]
    C --> D[RSF forward]
    D --> E[Token kiválasztás]
    E --> F[SSI és Ranker visszacsatolás]
    F --> G[Autoregresszív hurok]
    D --> H[NSIR gráf kódolás]
    H --> I[ESSO érvelés]
    H --> J[Surprise memória]
    H --> K[Temporális gráf]
    H --> L[FVE és SPE verifikáció]
```

A szerver a szöveget a MGT-vel tokenizálja, az embeddinget előrevetíti, az RSF vermen áthajtja,
majd a látens állapotból választ tokent. A választás az embeddingsorokkal számolt koszinusz
hasonlóságon alapul. A generálás autoregresszív hurkot futtat, a hurok a max_tokens értéknél áll
le. A relációs alrendszerek minden lépésben best-effort jelleggel futnak.

## A reverzibilis mag

Az RSF réteg két súlytenzort tart, az s_weight és a t_weight tenzorokat, mindkettő dim és dim
plusz 1 alakú. A forward két félen dolgozik, az x1 és az x2 félen. A skála az exp(clip(W_s x2 + b_s))
kifejezésből jön, a vágási tartomány mínusz 5 és 5 között van. Az x1 a skálával szorzódik, az x2 a
transzlációval tolódik. Az OFTB mix az (a mínusz b) és az (a plusz b) értékeket számolja négyzetgyök
kettővel osztva. A súlyok spektralnorma korlátot kapnak, a célérték 0.9, a power iteration 30 lépést
használ. A backward a y1 és y2 kimenetekből rekonstruálja a bemenetet, ezért nincs aktivációs
gyorsítótár. A Lean bizonyítás az oftb.lean fájlban igazolja a forward backward körutat.

## Az elnevezések

A MGT a Morpho Graph Tokenizer, az SSI a Succinct Semantic Index, az RSF a Reversible Scatter-Flow,
az SFD a Spectral Fisher Diagonalizer, az NSIR a Non Sequential Information Representation, az SSRG
a Self Similar Relational Graph, az R-GPU a Relational Graph Processing Unit, a CCK a Chaos Core
Kernel, a CREV a Continuous Relational Extraction and Validation, az ESSO az Entangled Stochastic
Symmetry Optimizer, az FNDS a Fractal Network Deployment System, az FVE a Formal Verification
Engine, az SPE a Security Proof Engine.

## A rendszer korlátai

A build néhány fájlra hivatkozik, amelyek nincsenek a checkoutban. A rtl mappa Haskell forrásai
hiányoznak, a tests mappa benchmarkjai hiányoznak. A GPU út csak a gpu kapcsolóval épül, a CPU
build CUDA stubokat használ. A cuda_bindings.zig a build_options értéke szerint választ a valós és
a stub API között.

# Core réteg: típusok, tenzor, memória, IO

## Fixpontos aritmetika

A types.zig négy fixpontos típust definiál. A FixedPoint16 nyolc tört bittel dolgozik, a
FixedPoint32 tizenhat tört bittel, a FixedPoint64 és a Fixed32_32 harminckét tört bittel. Minden
típusnak van fromFloat és toFloat függvénye, az aritmetikai műveletek túlcsordulást jeleznek.
A FixedPoint32 fromFloat függvénye 65536-tal szoroz, a FixedPoint16 256-tal, a FixedPoint64
4294967296-tal. A ComplexFixedPoint valós és képzetes részt tart, és komplex szorzást ad.

## A PRNG

A types.zig PRNG típusa négy u64 értéket tart, és xoshiro szerű lépést futtat. A next függvény
rotációt és xor műveleteket használ. A float és float64 függvények a [0,1) tartományba képeznek.
Az uniform függvény elutasításos mintavételezést használ, a normal függvény Box Müller
transzformációt. A reseed függvény operációs rendszer entrópiából SHA256 hasheléssel készít magot.

## A Tensor

A tensor.zig Tensor típusa igazított f32 tömböt tart, az igazítás 32 bájt. A Shape típus legfeljebb
nyolc dimenziót enged, és strides értékeket számol. A Tensor refcount és COW szemantikát használ.
A retain függvény növeli a referenciaszámot és beállítja a COW flaget, az ensureWritable függvény
első írásnál duplikálja a puffert. A view slice transpose broadcast és unsqueeze függvények
megosztott táron dolgoznak. A huge page allokáció 2 MiB lapokkal fut, a HugePageAllocator a
mmap hívást használ hugetlb flaggel.

## A GEMM

A tensor.zig nagy teljesítményű szorzást futtat Linux x86-64 rendszeren AVX2 és FMA utasításokkal.
A blokkméretek az NC 4096, KC 256, MC 256, NR 8, MR 8 értékek. A packA és packB függvények SIMD
másolást végeznek. A microKernel inline assemblyben írt 8x8 kimenetet számol vfmadd231ps
utasításokkal. A munkaszálak a fizikai magokra vannak pinelve, a fillEffectiveCoreIds függvény a
cgroup cpuset és topology fájlokat olvassa, és a cgroup v1 v2 kvótát is figyelembe veszi. A
benchmarkGemm függvény mintavételezett referencia ellenőrzést futtat, és GFLOPS értéket jelent.

## Az allokátorok

A memory.zig hat allokátort definiál. Az Arena egyetlen puffert oszt, az ArenaAllocator több
puffert tart. A SlabAllocator rögzített méretű lapokat oszt bitmap alapján. A PoolAllocator
szabadlistát használ. A BuddyAllocator kettő hatvány méretű blokkokat oszt állapotfa alapján.
A PageAllocator folytonos lapokat oszt. Minden allokátornak van secureDeinit vagy secureFree
változata, amely nullázza a memóriát. A secureZeroMemory függvény volatile pointeren ír.

## A sorok és a biztonságos memória

A memory.zig LockFreeQueue típusa sorszámozott cellákat használ, a sorszám teszi lehetővé a
blokkolásmentes enqueue és dequeue műveletet. A LockFreeStack cmpxchg hívással frissíti a tetejét.
A ReadWriteLock író-preferáló feltételváltozót használ. A ChaCha20 Poly1305 titkosítás az
EncryptedBlob és az EncryptedStorage típusokban érhető el. A compressMemory és decompressMemory
függvények RLE tömörítést végeznek.

## Az IO

Az io.zig MMAP típusa page igazított mmapet nyit, az append függvény újra mappeli a fájlt. A
BufferedReader max bájt korlátot tart, a readLine függvény a CR karaktert levágja. A DurableWriter
pufferelt írást és fsyncet végez. Az atomicWrite függvény temp fájlba ír, majd rename hívással
cserél. A hash64 függvény Wyhash hashelést és keverést használ, a magot entrópiából generálja.

## Az embedding

A learned_embedding.zig a LearnedEmbedding típust definiálja, amely weight grad és velocity
tenzorokat tart. A forward függvény tokensorokat sorokba képez, a backward függvény scatter add
műveletet végez. Az applyGradients függvény momentumos frissítést futtat. A save függvény a JEMB
mágia értéket írja, a load függvény ellenőrzi a verziót.

## A modellformátum

A model_io.zig a JAIDE40 formátumot definiálja, a mágia értéke JAIDE40, a verzió értéke 1.
A metaadatok JSON formátumúak. Az exportModel függvény minden bájtot SHA256 hash alá von, és a
fájl végére 32 bájtos checksumot ír. A sorrend az RSF, a Ranker, majd az MGT. Az embedding külön
fájlba kerül a .embedding utótaggal. Az importModel függvény a ComponentReader segítségével
streameli a komponenseket, és ellenőrzi a checksumot.

## A teszt és benchmark környezet

A _bench_deps.zig az rsf, a core_tensor és az sfd modulokat re exportálja. A build.zig tizenhét
teszt targetet definiál, ezek a test-all gyűjtő alatt futnak. A benchmark target a bench, amely a
bench_rsf, bench_matmul, bench_tensor_ops és bench_sfd futtathatókat építi. A replit.nix a fejlesztői
környezetet adja python és gcc csomagokkal.

# A modell: RSF, OFTB, MGT, SSI, Ranker, SFD

## Az RSF réteg

Az rsf.zig RSF típusa rétegek sorozatát tartja. A réteg két súlytenzort tart, az s_weight és a
t_weight tenzorokat, mindkettő dim és dim plusz 1 alakú, az utolsó oszlop a bias. A forward két
félen dolgozik. A skála az exp(clip(W_s x2 + b_s)) kifejezésből jön, a clip_min mínusz 5, a
clip_max 5. Az x1 a skálával szorzódik, a transzláció a W_t x1 + b_t kifejezés, az x2 ezzel
tolódik. A réteg bemenetén scatter fut permutációs indexekkel, a futhark_kernels.fut rsf_scatter
függvénye ugyanezt a lépést végzi.

## A súlyok inicializálása

A súlyok Xavier inicializálást kapnak, a határ a gyök(6 osztva (fan_in plusz fan_out)) képlet.
A bias oszlop nullázva van. A súlyok spektralnorma korlátot kapnak, a LAYER_TARGET_SPECTRAL_NORM
konstans értéke 0.9, a LAYER_SPECTRAL_POWER_ITERATIONS konstans értéke 30. A spektrális norma
becslése power iterationnel fut, a becslés a s_weight és a t_weight tenzorokon egyaránt fut.

## Az invertálhatóság

Az OFTB forward az (a mínusz b) és az (a plusz b) értékeket számolja a FRACTAL_SCALE konstanssal,
amely a négyzetgyök kettő reciproka. A backward a (a plusz b) és a (b mínusz a) értékeket számolja
ugyanazzal a konstanssal. A forward inverse tesztek 10 a mínusz 4 tűréssel futnak. A backward a
backwardFromOutputsRow függvényben az x2 értéket a y2 mínusz transzláció képlettel kapja, az x1
értéket a y1 osztva skála képlettel. Ezért nincs aktivációs gyorsítótár, a memóriaigény soronként
O(dim), a mélységtől függetlenül. A réteg Jacobi mátrixa háromszög alakú, a determináns a diagonális
elemeinek szorzata, a diagonális elemei az exp(s_j) értékek.

## A Lean bizonyítás

Az oftb.lean ScaleAlgebra struktúrája definiálja az add sub mul és scale műveleteket. A forwardCore
és backwardCore függvények a split_at és zipWith függvényeket használják. Az oftb_invertible tétel
a backward(forward L) egyenlő L állítást igazolja, az oftb_invertible_rev tétel a forward(backward L)
egyenlő L állítást. A feltétel az L hossza egyenlő dim plusz dim. A mix_round_trip tétel a
prekondíciókkal együtt igazolja a körutat.

## A GPU út

Az RSF GPU módban f16 súlyokat tölt fel az RSFAcceleratorba. A main.fut rsf_forward entry
függvénye a batched forwardot futtatja NaN és inf védelemmel. A main.fut rsf_backward entry
függvénye a súlygradienseket számolja. A trainStepFuthark függvény a teljes lépést a GPU-n futtatja.
A reconstruction_alpha konfiguráció alapértéke 0.3, a rekonstrukciós loss a
batch_compute_reconstruction_loss_masked entry függvényen fut, a rekonstrukciós gradiens a
batch_add_reconstruction_grad_masked entry függvényen. A training_step entry a forward és backward
és rekonstrukciót egy hívásban futtatja.

## A tokenizáló

Az mgt.zig MGT típusa token és id térképeket tart. A Language enum english és hungarian értékeket
tartalmaz. A magyar prefix lista tartalmazza a meg el fel le be ki rá át szét vissza szavakat, a
magyar szuffix lista a ság ség ban ben ba be ból ből szavakat. A SPECIAL_TOKENS konstansok a PAD
UNK BOS EOS értékeket adják, a PAD értéke 0, az UNK értéke 1, a BOS értéke 2, az EOS értéke 3.
Az encodeInternal függvény előbb a teljes szót keresi, majd morfológiai bontást, majd szubszó
bontást, végül bájt szintű fallbacket. A bájt szintű tokenek <xx> formátumúak, kis hexa értékkel.
A trainBPE függvény párhuzamos páranalízist futtat, a scanBpePairsParallel és a
rebuildBpeSequencesParallel függvények szálakra bontják a korpuszt.

## Az SSI index

Az ssi.zig SSI típusa hatvannégy vödrű trie. A bucketIndex függvény a pozíciót keveri, és a vödröt
adja. A levelek szegmenst és ütközési láncot tárolnak, a szegmens tokeneket pozíciót pontszámot és
anchor hash értéket tart. A computeSimilarity függvény popcount koszinuszt számol, a képlete a
popcount(h1 és h2) osztva gyök(popcount(h1) szor popcount(h2)). A retrieveTopK függvény
PriorityQueue kupacot használ. A serialize függvény a csomópont hash értékét is menti, a
deserialize függvény betöltéskor újraellenőrzi.

## A ranker

A ranker.zig Ranker típusa ngram_weights tömböt és lsh_hash_params tömböt tart. A súlyok az
1 osztva (i plusz 1) képlettel indulnak. A scoreSequence függvény a stableHash hívással számol
n gram pontszámot, és a diverzitást és az anchor közelséget is beszámítja. A scoreSequenceWithQuery
függvény a token átfedést és a Jaccard hasonlóságot súlyozza. A minHashSignature függvény az
lsh_hash_params párokat használja. A calibrateWeights függvény gradiens süllyedéssel hangolja a
súlyokat.

## Az optimalizáló

Az sfd.zig SFD típusa fisher_diag momentum_buffer és velocity_buffer tenzorokat tart. A fisher
diag a beta2 szerinti EMA értéket kap, és a fisher_max konstansra vágódik. A lépés az
m_hat szor lr osztva (gyök F plusz eps) képlet, és a clip_threshold értékre vágódik. A KFACBlock
computeInverseSqrt függvénye Newton iterációt használ, a maximális lépésszám 20. A SophiaSOAP
optimalizáló a KFAC blokkokat és a Hutchinson módszerrel becsült Hessian diagonált kombinálja.
A MixedPrecisionTrainer fp4 fp8 fp16 módokat támogat, a DynamicLossScaler backoff értéke 0.5,
a növekedési érték 2.0, a növekedési intervallum 2000 lépés.

## A modellfájl

A model_io.zig exportModel függvénye az RSF rétegeit a Tensor.save függvénnyel menti, a ranker
súlyait f32 bitként, a tokenizáló szókincsét rendezett sorrendben. Az importModel függvény
komponensenként olvas, és a checksumot ellenőrzi. A szerver a loadDistributedCheckpoint
függvényben a checkpoint formátumot is olvassa.

# Inference szerver és modellformátumok

## A szerver konfigurációja

Az inference_server.zig ServerConfig típusa adja a szerver alapértékeit. A port értéke 8080, a
host értéke 127.0.0.1, a max_connections értéke 100, a request_timeout_ms értéke 30000, a
rate_limit_per_minute értéke 60, a require_api_key értéke true. Az inference_server_main.zig
parancssori kapcsolókat dolgoz fel, a --port, --host, --model, --dataset, --require-api-key és
--allow-anonymous kapcsolókat. A JAIDE_MODEL_PATH környezeti változó a modell útvonalát adja.

## A betöltési folyamat

A loadModel függvény a mágia alapján dönt a formátumról. Az isDistributedCheckpoint függvény a
JAIDECKP mágia értéket keresi. A loadDistributedCheckpoint függvény a checkpoint formátumot
olvassa, és felépíti a teljes relációs vermet. A betöltés elemei a NSIR gráf, a CCK, az ESSO,
a surprise memória, a temporális gráf, a jelterjedés, a verified inference, a ZRuntime, a
FractalLPU, az R-GPU, a VPU, az FNDS, a CREV, az FVE, az SPE és a kvantum feladat adapter.
Minden elem hibattűrő, a hibák catch null ágba futnak.

## Az endpointok

A szerver három endpointot szolgál ki. A GET /v1/health a státuszt adja, a válasz tartalmazza az
uptime másodperceket és a modell betöltöttségét. A POST /v1/inference egy szöveget fogad, a kérés
mezői a text, a max_tokens és a return_embeddings. A POST /v1/batch_inference szöveglistát fogad,
a kérés mezője a texts. A hibakódok a 400, 401, 404, 413, 429, 500 és 503 értékek. Az API kulcs
ellenőrzése a Bearer séma szerint fut, a kulcs a JAIDE_API_KEY változóból jön. A rate limiter
csúszóablakos, IP címenként számol.

## Az inferencia folyamata

```mermaid
graph TD
    A[POST beérkezik] --> B[API kulcs ellenőrzés]
    B --> C[Rate limit ellenőrzés]
    C --> D[MGT tokenizálás]
    D --> E[Embedding forward]
    E --> F[RSF forward]
    F --> G[Token kiválasztás]
    G --> H[SSI és Ranker fallback]
    H --> I[Token hozzáfűzése]
    I --> J[Generálás vége]
    F --> K[Relációs mellékhatások]
    K --> L[JSON válasz]
```

A handleInference függvény a szöveget tokenizálja, az embeddinget előrevetíti, az RSF vermen
áthajtja. A selectTokenFromFlowState függvény a látens állapot és az embeddingsorok koszinusz
hasonlóságát számolja, a RESERVED_TOKEN_COUNT konstans értéke 4, az első négy token kimarad.
A generálás autoregresszív hurkot futtat, a hurok a max_tokens értéknél áll le. A fallback az SSI
retrieveTopK és a ranker topKHeap függvénye. A relációs mellékhatások minden lépésben best-effort
jelleggel futnak.

## A kontextus kezelés

A szerver nem használ KV cachet. A kontextust a temporális gráf és a surprise memória őrzi.
A TemporalGraph verziózott éleket és csomópontokat tart, a SurpriseMemoryManager a gyakran
használt blokkokat. A SSI a pozíció alapú szegmenseket indexeli, a ranker az n grammokat és a
MinHash aláírásokat használ. A surprise memória mintavétele strided, a JACCARD_SAMPLE_SIZE
konstans értéke 1000, a költség a bemenet méretétől független.

## A verifikáció a szerveren

A JAIDE_VERIFY környezeti változó bekapcsolja a VerifiedInferenceEngine betöltését. A
performVerifiedInference függvény elköteleződéseket ellenőriz. A FVE verifyGraph függvény a gráf
invariánsait ellenőrzi, az SPE proveInformationFlowSecurity függvény az információáramlást
bizonyítja. A JAIDE_REASONING_CYCLES változó az érvelési ciklusok számát adja, az alapértelmezés 1,
a maximális ciklusszám 50.

## A válasz formátum

A InferenceResponse toJson függvénye a tokens, text, input_tokens, embeddings és
processing_time_ms mezőket adja. A szöveg escape-elve van, az idézőjelek és a vezérlőkarakterek
kódoltak. A hibaválasz a sendError függvényből jön, a hibaüzenet JSON formátumú.

# Relációs és kvantum réteg

## Az NSIR gráf

A nsir_core.zig Qubit típusa két komplex amplitúdót tárol, az a és a b amplitúdót. A prob0 és
prob1 függvények a valószínűséget adják. A Node id adat qubit fázis és koherencia mezőket tart.
Az Edge minősége öt értéket vehet fel, a superposition entangled coherent collapsed fractal
értékeket. Az entangleNodes függvény Bell párt hoz létre, a Bell pár a Φ plusz állapot. A measure
függvény a két qubites kimenetet mintavételezi, a mérés után az élek collapsed állapotba kerülnek.
A topológia hash SHA256 alapú, a hash a node él és entanglement digestekből épül. A
bulkImportFromGPU függvény tranzakciós beszúrást végez, hiba esetén a beszúrt nodeok
visszagördülnek. A encodeInformation függvény SHA256 hash azonosítót készít, időbélyeg metaadatot
tesz, és legfeljebb három kapcsolatot hoz létre a meglévő nodeokkal.

## A kvantumlogika

A quantum_logic.zig QuantumState típusa két komplex amplitúdót fázist és entanglemend fokot tart.
A LogicGate enum tizenkét értéket tartalmaz, köztük a HADAMARD PAULI_X PAULI_Y PAULI_Z PHASE CNOT
TOFFOLI RELATIONAL_AND RELATIONAL_OR RELATIONAL_NOT RELATIONAL_XOR és FRACTAL_TRANSFORM értékeket.
A relációs kapuk két állapotot kombinálnak, és új állapotot fűznek a listához. A measure függvény
mintavételez, és összeomlasztja az állapotot. A serialize és deserialize függvények bináris
formátumot használnak.

## A ZRuntime

A z_runtime.zig ZRuntime típusa változókat tart, minden változó saját gráfot és kvantumlogikát
birtokol. Az assign függvény az értéket a gráfba kódolja. A relateTo függvény kvantumkorrelációval
súlyozott élt ad. A relationalOperation függvény AND OR XOR műveleteket végez. A
computeRelationalExpression függvény kifejezést elemez, a parser precedencia sorrendje az AND,
az XOR, az OR, majd az ENTANGLE. A propagateInformation függvény a gráfban terjed, és a
kapcsolódó változókat adja vissza.

## A CCK

A chaos_core.zig ChaosCoreKernel típusa tartalom címzésű tárat, feladatütemezőt és adatfolyam
elemzőt tart. A BLOCK_ID_SIZE konstans értéke 16, a tartalom hash mérete 16 bájt. A tároló
deduplikálja az azonos tartalmakat, a blokk állapotok a free allocated entangled migrating
értékek. Az entangleBlocks függvény két blokkot köt össze. A DynamicTaskScheduler prioritási sort
tart, az ütemező a mag terhelését és az adatlokalitást pontozza. Az executeCycle függvény
ütemez, tickel, és száz ciklusonként kiegyensúlyoz.

## Az R-GPU

A r_gpu.zig RelationalGraphProcessingUnit típusa kétdimenziós magrácsot és NoC hálózatot épít.
Az XY útválasztás a sor majd az oszlop mentén halad. A GraphIsomorphismProcessor kanonikus formát
számol, a kanonikus forma a fok súly és minőség értékekből áll. A DynamicEdgeWeighting négy
tényezőt kombinál, a történet temporális térbeli és szemantikai értékeket. A PowerGatingController
teljesítményköltségvetést tart. A distributeGraph függvény hiba esetén visszagördíti a helyi
gráfokat.

## Az ESSO

A esso_optimizer.zig EntangledStochasticSymmetryOptimizer típusa szimulált hűtést futtat. A
SymmetryGroup hét értéket tartalmaz, az identity reflection rotation 90 rotation 180 rotation 270
translation és custom rotation értékeket. A szimmetria transzformációk affin mátrixszal működnek,
a kompozíció és az inverz implementálva van. A detectSymmetries függvény a centroid momentumokat
számolja, a reflexió és rotáció pontszámok küszöbértéke 0.3. Az optimize függvény lépései az
élsúly és node fázis perturbációk, az új entanglement létrehozása, a szimmetria alkalmazása és az
él átkapcsolása. Az elfogadás a Metropolis szabály szerint történik, a hűtési ráta alapértéke
0.95, a stagnálás újrafűtést indít. Az undo log visszagörgeti a lépéseket.

## A CREV

A crev_pipeline.zig CREVPipeline típusa reláció kinyerést és validálást végez. A RelationalTriplet
subject relation object és confidence mezőket tart. A minták között a is a has contains located in
szövegek szerepelnek, a minta egyeztetés tőazonosságot használ. A validálás anomália pontszámot
számol, a pontszám a reláció statisztikákból jön. A konfliktus feloldás a magasabb bizalmat
választja. A KnowledgeGraphIndex három fordított indexet tart, a subject relation és object
indexeket. A StreamBuffer körkörös puffert használ, a kapacitása 10000.

## Az FNDS

A fnds.zig FractalTree típusa max_depth és branching_factor paramétereket kap. A gyerek szint a
node id hashéből választódik. A bejárási módok a pre post level és fractal értékek. A
fraktáldimenzió box számláló módszerrel számolódik. A SelfSimilarIndex mintákat helyekhez rendel.
A CoalescedHashMap koaleszcens láncolást használ. A LRUCache elem és memória korlátot tart. Az
FNDSManager fák és indexek gyűjteménye.

## A temporális gráf

A temporal_graph.zig TemporalGraph típusa verziózott nodeokat és éleket tart. A NodeVersion
verziót és időbélyeget tart, a TemporalNode verziókat ad hozzá. A getVersionAt függvény időpont
szerint keres, a rollback függvény korábbi verzióra áll. A TemporalEdge érvényességi ablakot tart.
A GraphSnapshot a verziókat időponthoz köti. A TemporalQuery időtartományt és szűrőket fogad, a
szűrők az entanglement superposition coherence értékekre vonatkoznak.

## A VPU

A vpu.zig SimdVector generikus típusa vektor műveleteket ad. A példányok az F32x4 F32x8 F64x2
F64x4 I32x4 I32x8 típusok. A RelationalVectorOps koszinuszt és softmaxot ad. A VPU a gráf
qubitjeiből embeddinget számol, a quantumVectorOps függvény theta és phi szögekkel forgat. A
LNSValue logaritmikus számrendszerbeli értéket tárol.

## Az érvelés

A reasoning_orchestrator.zig ReasoningOrchestrator típusa három szinten érvel. A lokális fázis
node és él perturbációt használ snapshotokkal, a globális fázis szimmetriát alkalmaz, a meta fázis
az ESSO optimalizálót futtatja. A runHierarchicalReasoningFull függvény ciklusban fut, a ciklus a
konvergencia elérésekor megáll. A default_target_energy konstans értéke 0.01. A maximális
ciklusszám 50.

## A surprise memória

A surprise_memory.zig SurpriseMemoryManager típusa a CCK tár felett dolgozik. A surprise három
összetevőből áll, a Jaccard eltérésből, a tartalom hash távolságból és a temporális újdonságból.
A temporális újdonság 24 órás ablakot használ. A mintavétel strided, a JACCARD_SAMPLE_SIZE
konstans értéke 1000. A megtartási prioritás kor és gyakoriság alapján számolódik, a költség a
bemenet méretétől független.

## A biztonsági és formális verifikáció

A security_proofs.zig SecurityProofEngine típusa bizonyításokat készít. Az InformationFlowAnalysis
tiltott áramlást keres, a NonInterferenceProver biszimulációt használ, az AccessControlVerifier a
szabályokat ellenőrzi. A formal_verification.zig FormalVerificationEngine típusa invariánsokat és
Hoare hármasokat ellenőriz, a TheoremProver rezolúciós keresést futtat. A type_theory.zig
TypeChecker típusa függő típusokkal dolgozik, a LinearTypeChecker lineáris típusokat ellenőriz.

## A C API

A c_api.zig a jaide előtagú függvényeket exportálja. A verzió értéke 4.1.0. A gráf műveletek a
node és él kezelést adják, a kvantum műveletek a kapukat és a mérést. Az optimalizáló műveletek a
jaide_optimize_graph függvényt használják. A hibakódok a JAIDE_SUCCESS értéktől a
JAIDE_ERROR_OUT_OF_MEMORY értékig terjednek.

# Hardver-gyorsítás, elosztott tanítás, verifikáció

## A Futhark kötések

A futhark_bindings.zig az átlátszatlan kontextus típusokat deklarálja, a struct_futhark_context és
a struct_futhark_context_config típusokat. A gpu_stub a build_options értéke szerint választ, GPU
módban extern függvényeket, CPU módban üres inline függvényeket ad. A futhark_kernels.fut a CPU
könyvtár forrása, f32 kerneleket tartalmaz. A matmul entry a tiled szorzást futtatja, a select_topk
entry a radix rendezést. A topk függvény a radix_sort_by_key hívást használja, ez az egyetlen külső
Futhark függőség, a futhark.pkg a diku-dk sorts 0.6.1 csomagot írja elő.

## A CUDA könyvtár

A main.fut a CUDA könyvtár forrása, f16 kerneleket tartalmaz. Az rsf_forward entry a batched
forwardot futtatja NaN és inf védelemmel, az rsf_backward entry a súlygradienseket számolja. A
sfd_update_mat entry a momentumos frissítést futtatja. A training_step entry a forward és backward
és rekonstrukciót egy hívásban futtatja. A batch_compute_reconstruction_loss_masked entry a
rekonstrukciós lossot számolja, a batch_add_reconstruction_grad_masked entry a rekonstrukciós
gradienst adja. Az embedding entry függvények a forward backward update és spektrális
normalizálást adják. A graph_batch_encode entry a hash és qubit tömböket készíti a
bulkImportFromGPU függvényhez.

## Az accel interfész

A accel_interface.zig FutharkContext típusa a konfigurációt és a kontextust kezeli. A
JAIDE_FUTHARK_CACHE környezeti változó a NVRTC kernel cache útvonalát adja. A PinnedMemory
cudaHostAlloc hívással készül. A RSFAccelerator típusa f16 súlyokat tölt fel, és forward
training loss backward és SFD update műveleteket ad. Az EmbeddingAccelerator és a
FrozenEmbeddingAccelerator típusok az embedding műveleteket adják.

## A CUDA kötések

A cuda_bindings.zig a CUDA függvényeket deklarálja, a cudaHostAlloc cudaMalloc cudaMemcpy
cudaMemset és a stream függvényeket. A RealApi extern függvényeket, a StubApi hibát visszaadó
függvényeket tartalmaz. Az api konstans a build_options értéke szerint választ, CPU build esetén
a stub API fut.

## A Fractal LPU

A fractal_lpu.zig FractalLPU típusa fraktál memória hierarchiát épít. A FractalTile típusa
szintenként négy gyereket tart, a compute unitok száma kettő a szint hatványán. A buildHierarchy
függvény a tileokat osztja, a mapNode függvény a node hashét a tileokba rendezi. Az
executeFixedPoint függvény Q16.16 skálázást futtat i32 értékeken.

## Az NCCL kötések

A nccl_bindings.zig az NCCL függvényeket deklarálja. A ncclResult_t enum az eredményeket, a
ncclDataType_t enum az adattípusokat, a ncclRedOp_t enum a redukciókat adja. A deklarált függvények
a ncclGetUniqueId ncclCommInitRank ncclAllReduce ncclBroadcast ncclReduce ncclAllGather és a
ncclReduceScatter. A CUDA függvények egy részét is deklarálja.

## A GPU koordinátor

A gpu_coordinator.zig GPUCoordinator típusa a CUDA eszközöket és a kollektívákat kezeli. A
függvények az allReduceFloat32 allReduceFloat16 allReduceFloat16Grouped broadcastFloat32
allGatherFloat32 és reduceScatterFloat32. Minden hívás checkCuda vagy checkNccl ellenőrzésen fut
át, hiba esetén a hibaüzenet a standard kimenetre kerül.

## A Modal kliens

A modal_gpu.zig ModalGPUClient típusa a Modal REST szolgáltatást hívja. A deployTrainingJob
függvény a B300 és B200 GPUkat preferálja, a gpu_count értéke 8. A getJobStatus függvény a feladat
állapotát kéri. A sendRequest függvény Bearer hitelesítést használ.

## A disztribúált trainer

A distributed_trainer_futhark.zig DistributedTrainerFuthark típusa a tréning mag. A TrainerConfig
learning_rate alapértéke 0.001, a checkpoint_version alapértéke 8, az embedding_seed alapértéke 42,
a reconstruction_alpha alapértéke 0.3. A trainStepFuthark függvény a f16 GPU utat használja, a
gradiens all reduce NCCL segítségével fut. A relációs fázisok 50 lépésenként futnak. A
saveCheckpoint függvény a JAIDECKP formátumba ír, a loadCheckpoint függvény olvassa. A checkpoint
a szerver által is olvasható.

## A tréning belépési pont

A main_distributed_futhark.zig main függvénye a parancssori és környezeti beállításokat dolgozza
fel. A JAIDE_MODEL_DIM JAIDE_NUM_LAYERS JAIDE_VOCAB_FILE JAIDE_DATASET és JAIDE_CHECKPOINT
változókat olvassa. Az adatkészletet rankonként osztja szét, a GPU koordinátort inicializálja, és
két fázisú tréninget futtat. Az A fázis a rekonstrukció, a B fázis a relációs és érvelési fázis.

## A Lean verifikáció

Az oftb.lean fájl a OFTB körutat bizonyítja. A ScaleAlgebra struktúra a műveleteket definiálja,
az oftb_invertible és az oftb_invertible_rev tételek a körutat igazolják. A Tensor struktúra a
h_valid és h_len invariánsokat tartja, a ValidShape predikátum a nem üres alakot követeli meg.

## A Circom áramkör

Az inference_trace.circom fájl Circom 2.1.8 szintaxist használ. A FIXED_POINT_SCALE konstans
értéke 1e6. A SafeIsZero sablon az inverz ellenőrzést végzi, a SignedAbs sablon az abszolút értéket
bontja. A PoseidonCommit sablon a Poseidon kaput használ, a VerifyMerkleProof sablon út elemeket
ellenőriz. A FullInferenceProof sablon 8 réteget 32 dimenziót és 64 batcht vár, a publikus
bemenetek a tokens expected_output input_commitment output_commitment értékek, a kimenet az
is_valid jel.

## A ZK eszközök

A zk_verification.zig CommitmentScheme típusa SHA256 hash alapú elköteleződést ad. A RangeProof
értéktartományt bizonyít, a MembershipProof Merkle fát használ, a SchnorrSignature aláírás
ellenőrzést ad. A SecureAggregation küszöbértéket használ. A dataset_obfuscation.zig Paillier
kulcspárt generál, a kulcs 128 bites prímekből épül, a HomomorphicEncryption additív titkosítást
ad.

## A verifikált inferencia

A verified_inference_engine.zig VerifiedInferenceEngine típusa elköteleződéseket és bizonyításokat
tart. A modell hash Blake3 alapú. A performVerifiedInference függvény elköteleződéseket ellenőriz,
a performVerifiedInferenceWithZK függvény ZK bizonyítást is használ. A BatchVerifier és a
ProofAggregator típusok a bizonyítások kötegelt ellenőrzését adják.

## A scriptek

A modal_status_bench.py a Modal felhőben futtat benchmarkot. A GPU specifikáció a B200 plusz 8
érték, a modell dim 5120, a rétegek száma 54, a batch méret 64. A setup_modal_token.sh a tokeneket
szanitizálja, a kutyamajom profilt aktiválja. Az upload_vocab.py a tokenizer.vocab fájlt tölti fel
a jaide-bench-data volume-ba.
