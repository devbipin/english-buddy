def snd(id, grapheme, ipa, keyword, emoji, mr_hint=""):
    return dict(id=id, grapheme=grapheme, ipa=ipa, keyword=keyword, emoji=emoji, marathiHint=mr_hint)
def w(word, emoji, segments):
    return dict(word=word, emoji=emoji, segments=segments.split("-"))

ALPHA = [("a","æ","apple","🍎"),("b","b","ball","⚽"),("c","k","cat","🐈"),("d","d","dog","🐕"),("e","ɛ","egg","🥚"),
 ("f","f","fish","🐟"),("g","g","goat","🐐"),("h","h","hat","👒"),("i","ɪ","insect","🐞"),("j","dʒ","jam","🍓"),
 ("k","k","kite","🪁"),("l","l","lion","🦁"),("m","m","moon","🌙"),("n","n","nest","🪺"),("o","ɒ","octopus","🐙"),
 ("p","p","pen","🖊️"),("q","kw","queen","👸"),("r","r","rabbit","🐇"),("s","s","sun","☀️"),("t","t","tiger","🐅"),
 ("u","ʌ","umbrella","☂️"),("v","v","van","🚐"),("w","w","watch","⌚"),("x","ks","box","📦"),("y","j","yak","🐂"),("z","z","zebra","🦓")]

P = []
P.append(dict(level=1, title="Alphabet sounds", marathiTitle="अक्षरांचे उच्चार",
  intro="Every letter has a name and a sound. The letter name of B is 'bee'. The letter sound of B is /b/, like in ball.",
  marathiIntro="प्रत्येक अक्षराला एक नाव आणि एक उच्चार (ध्वनी) असतो. B चे नाव 'बी' आहे, पण त्याचा ध्वनी /ब/ आहे, जसा ball मध्ये.",
  sounds=[snd("l_"+l, l, ipa, kw, e) for l, ipa, kw, e in ALPHA],
  words=[w(kw, e, kw) for l, ipa, kw, e in ALPHA]))
P.append(dict(level=2, title="Short vowel sounds", marathiTitle="ऱ्हस्व स्वर",
  intro="The five vowels are a, e, i, o, u. Each has a short sound.",
  marathiIntro="a, e, i, o, u हे पाच स्वर आहेत. प्रत्येकाचा एक छोटा (ऱ्हस्व) उच्चार असतो.",
  sounds=[snd("v_a","a","æ","cat","🐈","ॲ"),snd("v_e","e","ɛ","bed","🛏️","ए"),snd("v_i","i","ɪ","sit","🪑","इ"),snd("v_o","o","ɒ","hot","🔥","ऑ"),snd("v_u","u","ʌ","sun","☀️","अ")],
  words=[w("cat","🐈","c-a-t"),w("bed","🛏️","b-e-d"),w("sit","🪑","s-i-t"),w("hot","🔥","h-o-t"),w("sun","☀️","s-u-n"),w("map","🗺️","m-a-p"),w("leg","🦵","l-e-g"),w("pig","🐖","p-i-g"),w("pot","🍲","p-o-t"),w("bus","🚌","b-u-s")]))
P.append(dict(level=3, title="CVC words", marathiTitle="तीन ध्वनींचे शब्द",
  intro="CVC words have a consonant, a vowel and a consonant. Say each sound, then blend them: c - a - t, cat!",
  marathiIntro="CVC शब्दांमध्ये व्यंजन, स्वर आणि व्यंजन असे तीन ध्वनी असतात. प्रत्येक ध्वनी म्हणा आणि जोडा: c - a - t, cat!",
  sounds=[], families=[["cat","bat","mat","hat"],["pen","hen","ten"],["pin","fin","win"],["dog","log","fog"],["sun","fun","run"]],
  words=[w("cat","🐈","c-a-t"),w("bat","🦇","b-a-t"),w("mat","🧘","m-a-t"),w("hat","👒","h-a-t"),w("pen","🖊️","p-e-n"),w("hen","🐔","h-e-n"),w("ten","🔟","t-e-n"),
         w("pin","📌","p-i-n"),w("fin","🦈","f-i-n"),w("win","🏆","w-i-n"),w("dog","🐕","d-o-g"),w("log","🪵","l-o-g"),w("fog","🌫️","f-o-g"),w("sun","☀️","s-u-n"),w("fun","🎉","f-u-n"),w("run","🏃","r-u-n")]))
P.append(dict(level=4, title="Consonant blends", marathiTitle="जोडव्यंजने",
  intro="In a blend, two consonants come together and we hear both sounds: b + l = bl, as in blue.",
  marathiIntro="जोडव्यंजनात दोन व्यंजने एकत्र येतात आणि दोन्हींचे ध्वनी ऐकू येतात: b + l = bl, जसे blue.",
  sounds=[snd("b_"+b, b, b, kw, e) for b, kw, e in [("bl","blue","🔵"),("cl","clock","🕰️"),("fl","flag","🚩"),("pl","plane","✈️"),("sl","slide","🛝"),
    ("br","bread","🍞"),("cr","crab","🦀"),("dr","drum","🥁"),("fr","frog","🐸"),("gr","grapes","🍇"),("tr","tree","🌳"),
    ("st","star","⭐"),("sp","spoon","🥄"),("sk","skate","⛸️"),("sm","smile","😃"),("sn","snake","🐍")]],
  words=[w("blue","🔵","b-l-ue"),w("clap","👏","c-l-a-p"),w("flag","🚩","f-l-a-g"),w("plum","🫐","p-l-u-m"),w("slip","🩴","s-l-i-p"),w("crab","🦀","c-r-a-b"),w("drum","🥁","d-r-u-m"),w("frog","🐸","f-r-o-g"),w("grin","😁","g-r-i-n"),w("trip","🧳","t-r-i-p"),w("stop","🛑","s-t-o-p"),w("spot","🔴","s-p-o-t"),w("skip","🦘","s-k-i-p"),w("snap","🫰","s-n-a-p")]))
P.append(dict(level=5, title="Digraphs", marathiTitle="दोन अक्षरे, एक ध्वनी",
  intro="A digraph is two letters that make one new sound: s + h = sh, as in ship.",
  marathiIntro="दोन अक्षरे मिळून एकच नवीन ध्वनी तयार होतो: s + h = sh (श), जसे ship.",
  sounds=[snd("d_sh","sh","ʃ","ship","🚢","श"),snd("d_ch","ch","tʃ","chair","🪑","च"),snd("d_th","th","θ","thumb","👍","थ़"),snd("d_ph","ph","f","phone","📱","फ़"),snd("d_wh","wh","w","whale","🐋","व"),snd("d_ck","ck","k","duck","🦆","क")],
  words=[w("ship","🚢","sh-i-p"),w("fish","🐟","f-i-sh"),w("chin","🙂","ch-i-n"),w("chip","🍟","ch-i-p"),w("thin","📄","th-i-n"),w("bath","🛁","b-a-th"),w("phone","📱","ph-o-ne"),w("whip","🪢","wh-i-p"),w("duck","🦆","d-u-ck"),w("sock","🧦","s-o-ck")]))
P.append(dict(level=6, title="Long vowels and magic e", marathiTitle="दीर्घ स्वर आणि मॅजिक e",
  intro="A silent e at the end makes the vowel say its name: cap becomes cape, kit becomes kite.",
  marathiIntro="शब्दाच्या शेवटी न उच्चारलेला e आला की आधीचा स्वर त्याचे नाव म्हणतो: cap चे cape, kit चे kite होते.",
  sounds=[snd("m_a","a_e","eɪ","cake","🎂"),snd("m_i","i_e","aɪ","kite","🪁"),snd("m_o","o_e","oʊ","rose","🌹"),snd("m_u","u_e","juː","cube","🧊"),snd("m_e","e_e","iː","these","👉")],
  pairs=[["cap","cape"],["kit","kite"],["hop","hope"],["cub","cube"],["tap","tape"],["pin","pine"]],
  words=[w("cake","🎂","c-a_e-k"),w("kite","🪁","k-i_e-t"),w("rose","🌹","r-o_e-s"),w("cube","🧊","c-u_e-b"),w("lake","🏞️","l-a_e-k"),w("bike","🚲","b-i_e-k"),w("bone","🦴","b-o_e-n"),w("tube","🧪","t-u_e-b")]))
P.append(dict(level=7, title="Vowel teams and sight words", marathiTitle="स्वरजोड्या आणि सरावाचे शब्द",
  intro="When two vowels go walking, the first one often does the talking: rain, boat, seed. Sight words are words we learn to read by heart.",
  marathiIntro="दोन स्वर एकत्र आले की बहुधा पहिला स्वर त्याचे नाव म्हणतो: rain, boat, seed. सरावाचे (sight) शब्द आपण पाहताक्षणी ओळखायला शिकतो.",
  sounds=[snd("t_ai","ai","eɪ","rain","🌧️"),snd("t_ee","ee","iː","tree","🌳"),snd("t_oa","oa","oʊ","boat","⛵"),snd("t_oo","oo","uː","moon","🌙"),snd("t_ea","ea","iː","leaf","🍃")],
  words=[w("rain","🌧️","r-ai-n"),w("tree","🌳","t-r-ee"),w("boat","⛵","b-oa-t"),w("moon","🌙","m-oo-n"),w("leaf","🍃","l-ea-f"),w("seed","🌱","s-ee-d"),w("goat","🐐","g-oa-t"),w("food","🍛","f-oo-d")],
  sightWords=["the","a","is","are","was","to","said","you","we","they","he","she","my","of","have","come","here","there","what","where","one","two","look","like","said","do","go","no","so","all"]))

SP = []
def sc(id, title, mr_title, emoji, turns):
    SP.append(dict(id=id, title=title, marathiTitle=mr_title, emoji=emoji,
        turns=[dict(prompt=p, expected=e, model=m, marathiHint=h) for p, e, m, h in turns]))
# expected: list of keyword groups; every group must have at least one match. '{name}' is replaced by the child's name.
sc("intro","Introducing yourself","स्वतःची ओळख","🙋",[
 ("What is your name?",[["my name is","i am","i'm"]],"My name is {name}.","तुझे नाव सांग: My name is ..."),
 ("How old are you?",[["years","year","eight","seven","nine","8","7","9"]],"I am eight years old.","तुझे वय सांग: I am ... years old."),
 ("Where do you live?",[["live","pune","in"]],"I live in Pune.","तू कुठे राहतोस? I live in ..."),
 ("Which class are you in?",[["class","grade","standard","second","two","2"]],"I am in Grade 2.","तू कोणत्या इयत्तेत आहेस? I am in Grade ...")])
sc("family","Talking about your family","कुटुंबाबद्दल बोलणे","👨‍👩‍👧",[
 ("How many people are there in your family?",[["three","four","five","six","seven","3","4","5","6","7","people","members"]],"There are four people in my family.","तुझ्या कुटुंबात किती लोक आहेत? There are ... people in my family."),
 ("What does your mother like?",[["likes","like","loves"]],"My mother likes cooking.","आईला काय आवडते? My mother likes ..."),
 ("Do you have a brother or a sister?",[["yes","no","brother","sister"]],"Yes, I have a sister.","तुला भाऊ किंवा बहीण आहे का? Yes, I have a ... / No, I do not.")])
sc("teacher","Talking to your teacher","शिक्षकांशी बोलणे","🧑‍🏫",[
 ("Good morning! How are you today?",[["fine","good","great","well","okay","ok","happy"]],"Good morning, teacher! I am fine, thank you.","तू कसा आहेस? I am fine, thank you."),
 ("You forgot your notebook. What will you say?",[["sorry"]],"Sorry, teacher. I forgot my notebook.","माफी मागताना Sorry म्हणतात."),
 ("You did not understand. What can you ask?",[["please","again","repeat","explain"]],"Please can you explain again?","पुन्हा सांगायला सांग: Please explain again.")])
sc("permission","Asking for permission","परवानगी मागणे","🙏",[
 ("You want to drink water in class. What will you ask?",[["may i","can i","please"],["water","drink"]],"May I drink water, please?","परवानगी मागताना May I ... please? म्हणतात."),
 ("You want to go to the washroom. What will you ask?",[["may i","can i","please"],["washroom","toilet","bathroom","go"]],"May I go to the washroom, please?","May I go to the washroom, please?"),
 ("You want to borrow your friend's eraser. What will you say?",[["may i","can i","please"],["eraser","rubber","borrow","use"]],"Can I borrow your eraser, please?","Can I borrow your eraser, please?")])
sc("friends","Talking to friends","मित्रांशी बोलणे","🧑‍🤝‍🧑",[
 ("Hi! Do you want to play with me?",[["yes","sure","okay","ok","no","let's","lets"]],"Yes! Let's play together.","Yes, let's play! म्हणजे हो, चल खेळूया."),
 ("What game do you like?",[["like","cricket","football","hide","tag","carrom","chess","game"]],"I like cricket.","तुला कोणता खेळ आवडतो? I like ..."),
 ("What is your favourite colour?",[["red","blue","green","yellow","pink","orange","purple","black","white","colour","color"]],"My favourite colour is blue.","My favourite colour is ...")])
sc("shopping","Shopping","खरेदी","🛒",[
 ("Welcome to the shop! What do you want?",[["want","like","please","give"]],"I want two bananas, please.","तुला काय हवे आहे? I want ... please."),
 ("How many apples do you want?",[["one","two","three","four","five","six","1","2","3","4","5","6","apples"]],"I want three apples, please.","किती? I want ... apples."),
 ("That is twenty rupees. Here are your apples!",[["thank"]],"Thank you!","वस्तू मिळाल्यावर Thank you म्हण.")])
sc("restaurant","Visiting a restaurant","उपाहारगृहात","🍽️",[
 ("Hello! What would you like to eat?",[["like","want","please","dosa","idli","pav","rice","pizza","sandwich"]],"I would like a dosa, please.","I would like ... please."),
 ("What would you like to drink?",[["water","juice","milk","lassi","please","like"]],"Some mango juice, please.","Some ... please."),
 ("Is the food tasty?",[["yes","tasty","good","delicious","nice"]],"Yes, it is very tasty!","Yes, it is very tasty!")])
sc("school_talk","Talking about school","शाळेबद्दल बोलणे","🏫",[
 ("What is the name of your favourite subject?",[["english","maths","math","science","marathi","hindi","drawing","art","subject","evs"]],"My favourite subject is English.","My favourite subject is ..."),
 ("How do you go to school?",[["bus","car","walk","cycle","bicycle","auto","rickshaw","van","scooter"]],"I go to school by bus.","I go to school by ..."),
 ("What do you do at recess?",[["eat","play","lunch","talk","run"]],"I eat my lunch and play with friends.","मधल्या सुट्टीत तू काय करतोस? I ... ")])
sc("describe","Describing pictures","चित्राचे वर्णन","🖼️",[
 ("Look: 🐘🌳. What can you see?",[["elephant"]],"I can see an elephant near a tree.","I can see a ..."),
 ("Look: 🧒⚽🌞. What is the boy doing?",[["play","playing","kick","football","ball"]],"The boy is playing football.","The boy is ...ing."),
 ("Look: 🐈📦. Where is the cat?",[["box","in","inside"]],"The cat is in the box.","The cat is in the ...")])
sc("hobbies","Talking about hobbies","छंदांबद्दल बोलणे","🎨",[
 ("What do you like to do on Sunday?",[["like","play","draw","read","watch","sleep","cycle","swim"]],"I like to draw on Sunday.","I like to ... on Sunday."),
 ("Do you like drawing or singing?",[["drawing","singing","draw","sing","both","like"]],"I like drawing.","I like ..."),
 ("Why do you like it?",[["because","fun","happy","nice","good","like"]],"Because it is fun!","Because it is ...")])
sc("questions","Asking and answering questions","प्रश्न विचारणे व उत्तर देणे","❓",[
 ("Ask me my name.",[["what"],["name"]],"What is your name?","What is your name? असे विचार."),
 ("Ask me where I live.",[["where"],["live"]],"Where do you live?","Where do you live? असे विचार."),
 ("Ask me how I am.",[["how"],["you"]],"How are you?","How are you? असे विचार.")])
sc("routine","Daily routine","दिनचर्या","⏰",[
 ("What time do you wake up?",[["wake","get up","o'clock","clock","six","seven","five","6","7","5","morning"]],"I wake up at seven o'clock.","I wake up at ... o'clock."),
 ("What do you do after waking up?",[["brush","wash","bath","drink","exercise","pray","teeth"]],"I brush my teeth.","I brush my teeth."),
 ("What do you do before sleeping?",[["read","brush","pray","story","sleep","change","dinner"]],"I read a story before sleeping.","I ... before sleeping.")])

MR2EN = [("मी आनंदी आहे.","I am happy."),("हे माझे पुस्तक आहे.","This is my book."),("मला आंबा आवडतो.","I like mango."),
 ("तू कसा आहेस?","How are you?"),("माझे नाव अयान आहे.","My name is Ayan."),("कुत्रा धावतो.","The dog runs."),
 ("आकाश निळे आहे.","The sky is blue."),("मी शाळेत जातो.","I go to school."),("कृपया मला पाणी द्या.","Please give me water."),("आज पाऊस पडत आहे.","It is raining today.")]
