import QtQuick
import QtTest
import "qt"
import "qt/CopyKeys.js" as CopyKeys
Item {
 width:790; height:530
 TestStore {id:db}
 NoteEditor {id:a;slot:0;store:db;grid:"#9975ce";heading:"#403250";anchors.fill:parent; padding:20; color:"#c0caf5";font.pixelSize:21; font.family:"Noto Sans Arabic UI"; background: Rectangle{color:"#20212e"}}
 property string triggered: ""
 Shortcut { sequence:"Ctrl+K"; onActivated: triggered="K" }
 Shortcut { sequence:"Ctrl+R"; onActivated: triggered="R" }
 Shortcut { sequence:"Ctrl+P"; onActivated: triggered="P" }
 Shortcut { sequence:"Ctrl+D"; onActivated: triggered="D" }
 Shortcut { sequence:"Ctrl+I"; onActivated: triggered="I" }
 Shortcut { sequence:"Ctrl+E"; onActivated: triggered="E" }
 Shortcut { sequence:"Ctrl+N"; onActivated: triggered="N" }
 Shortcut { sequence:"Ctrl+F"; onActivated: triggered="F" }
 TestCase{
  function test_shortcuts(){
    for(const k of "KRPDIENF".split("")){
      triggered=""; keyClick(k.charCodeAt(0),Qt.ControlModifier);compare(triggered,k)
    }
  }
  name:"OmaNote"; when:windowShown
  readonly property string sample:"### ۲. ممیزی مستقل و سخت‌گیرانه\n\n- تست **بولد**\n- دوم\n\n| ستون | مقدار |\n|---|---|\n| اول | عدد |\n| دوم | سوم |\n\nپایان"
  function reset(value){
   db.ready=false; db.busyKeys=[]; db.preferences.textDirection="auto"; db.preferences.markdown=true;db.preferences.tables=true
   db.drafts=[value,"other"];db.info=[{},{}];db.histories=[];a.sourceMode=false;a.slot=0;db.ready=true;a.forceActiveFocus()
   verify(!a.fallback)
  }
  function init(){reset(sample)}
  function test_direction(){
   const value="English\nسلام دنیا\nBrave و NVIDIA هر دو دارن دانلود می‌شن.\n- Status: **OK**"
   reset(value);wait(60)
   verify(a.positionToRectangle(0).x<100)
   verify(a.positionToRectangle(8).x>600)
   verify(a.positionToRectangle(a.plain().indexOf("Brave")).x>450)
   verify(a.positionToRectangle(a.plain().indexOf("Status")).x<110)
   db.preferences.textDirection="rtl";wait(60)
   verify(a.positionToRectangle(0).x>500)
   db.preferences.textDirection="ltr";wait(60)
   verify(a.positionToRectangle(8).x<200)
   compare(db.drafts[0],value)
   db.preferences.textDirection="auto"
   a.sourceMode=true;compare(a.horizontalAlignment,TextEdit.AlignLeft)
   compare(a.plain(),value)
  }
  function test_directionTyped(){
   reset("سلام");a.cursorPosition=a.length;keyClick(Qt.Key_Return);keyClick(Qt.Key_A);wait(110)
   compare(db.drafts[0],"سلام\na")
   verify(a.positionToRectangle(0).x>600)
   verify(a.positionToRectangle(a.length).x<100)
   keyClick(Qt.Key_B);compare(db.drafts[0],"سلام\nab")
  }
  function test_tableDirection(){
   const value="| Name | Qty |\n|---|---|\n| Apple | 2 |"
   reset(value)
   verify(a.plain().startsWith("\ufdd0Name\ufdd0Qty"))
   a.cursorPosition=a.plain().indexOf("Apple")+5;keyClick(Qt.Key_X)
   compare(db.drafts[0],value.replace("Apple","Applex"))
   reset(sample)
   verify(a.plain().includes("\ufdd0مقدار\ufdd0ستون"))
   db.preferences.textDirection="ltr"
   verify(a.plain().includes("\ufdd0ستون\ufdd0مقدار"))
   compare(db.drafts[0],sample)
  }
  function test_legacyHtmlDirection(){
   reset("Test")
   db.info=[{formatted:'<p dir="rtl"><span style="font-weight:700;">Test</span></p>'},{}]
   a.load(0);wait(60)
   verify(a.positionToRectangle(0).x<100)
   verify(a.text.includes("font-weight:700"))
   compare(db.drafts[0],"Test")
  }
  function test_heading(){
   verify(!a.plain().includes("###"))
   verify(a.text.includes("font-weight:700"));verify(a.text.includes("<table"))
   wait(40)
   a.cursorPosition=1;keyClick(Qt.Key_X)
   compare(db.drafts[0],sample.replace("۲.","۲x."))
   verify(a.canStepBack)
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
   keyClick(Qt.Key_Y,Qt.ControlModifier);compare(db.drafts[0],sample.replace("۲.","۲x."))
  }
  function test_cell(){
   a.cursorPosition=a.plain().indexOf("عدد")+1
   keyClick(Qt.Key_X);compare(db.drafts[0],sample.replace("عدد","عxدد"))
   a.slot=1;a.slot=0
   verify(a.plain().includes("عxدد"));verify(a.text.includes("<table"))
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
   keyClick(Qt.Key_Y,Qt.ControlModifier);compare(db.drafts[0],sample.replace("عدد","عxدد"))
   db.preferences.tables=false
   verify(!a.text.includes("<table"));verify(a.plain().includes("|---|"))
   db.preferences.markdown=false
   compare(a.plain(),db.drafts[0])
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
  }
  function test_paste(){
   reset("");a.insert(0,sample.replace(/\n/g,"<br/>"));wait(120)
   compare(db.drafts[0],sample);verify(a.text.includes("<table"))
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],"")
   keyClick(Qt.Key_Y,Qt.ControlModifier);compare(db.drafts[0],sample)
  }
  function test_bold(){
   const i=a.plain().indexOf("بولد")
   a.select(i,i+4);keyClick(Qt.Key_X);compare(db.drafts[0],sample.replace("بولد","x"))
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
   a.select(i,i+4); keyClick(Qt.Key_Delete);wait(90);compare(db.drafts[0],sample.replace("**بولد**",""))
  }
  function test_lock(){
   a.cursorPosition=a.length;keyClick(Qt.Key_X);db.change(0,"locked",true)
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample+"x")
   db.change(0,"locked",false);keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
  }
  function test_plain(){
   reset("سلام.\nچطوری؟\nچه خبر؟ چیکارا میکنی؟؟");a.cursorPosition=a.length
   for(let i=0;i<3;i++)keyClick(Qt.Key_Up)
   compare(a.cursorPosition,0); keyClick(Qt.Key_X)
   for(let i=0;i<3;i++)keyClick(Qt.Key_Down)
   compare(a.cursorPosition,a.length)
   keyClick(Qt.Key_Z,Qt.ControlModifier);verify(!a.plain().includes("x"))
  }
  function test_all(){
   a.selectAll();keyClick(Qt.Key_Backspace);wait(90)
   compare(db.drafts[0],"");keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
  }
  function test_rich(){
   reset("");a.insert(0,"<ul><li><b>سلام</b></li><li>تست</li></ul>")
   wait(90);verify(!!db.info[0].formatted)
   a.slot=1;a.slot=0
   verify(a.text.includes("font-weight:700"))
  }
  function test_typed(){
   reset(""); for(let k of [Qt.Key_A,Qt.Key_B,Qt.Key_C])keyClick(k)
   compare(db.drafts[0],"abc");keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],"")
   keyClick(Qt.Key_Y,Qt.ControlModifier);compare(db.drafts[0],"abc")
  }
  function test_emptyCell(){
   reset("| A | B |\n|---|---|\n|  | 2 |")
   a.cursorPosition=a.plain().indexOf("\ufdd0\ufdd0")+1
   keyClick(Qt.Key_X)
   verify(db.drafts[0].includes("| x | 2 |"));a.load(0);verify(a.text.includes("<table"))
  }
  function test_box(){
   reset("┌──┬──┐\n│الف│ب│\n├──┼──┤\n│ج│د│\n└──┴──┘")
   verify(a.text.includes("<table"));a.cursorPosition=a.plain().indexOf("الف")+2;keyClick(Qt.Key_X)
   verify(db.drafts[0].includes("الxف"))
  }
  function test_enter(){
   reset("### Title\n- **Hello**\nworld")
   a.cursorPosition=5;keyClick(Qt.Key_Return);wait(100)
   compare(db.drafts[0],"### Title\n\n- **Hello**\nworld")
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],"### Title\n- **Hello**\nworld")
  }
  function test_pasteHtmlTable(){
   reset(""); a.insert(0,"<table><tr><td>A</td><td>B</td></tr><tr><td>12</td><td>34</td></tr></table>");wait(120)
   verify(a.text.includes("<table"));verify(db.drafts[0].startsWith("| A | B |"));verify(!db.drafts[0].includes("\ufdd0"))
  }
  function test_modes(){
   a.sourceMode=true;compare(a.plain(),sample)
   a.cursorPosition=sample.length;keyClick(Qt.Key_X);compare(db.drafts[0],sample+"x")
   a.sourceMode=false;verify(a.text.includes("<table"))
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],sample)
  }
  function test_keyboardPaste(){
   reset("");a.insert(0,"### Test");wait(100)
   compare(a.plain(),"Test")
   a.cursorPosition=a.length;keyClick(Qt.Key_X);compare(db.drafts[0],"### Testx")
   keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],"### Test")
  }
  function test_crossNote(){
   reset(""); keyClick(Qt.Key_X);a.slot=1;keyClick(Qt.Key_Y);a.slot=0;keyClick(Qt.Key_Z,Qt.ControlModifier)
   compare(db.drafts[0],"");compare(db.drafts[1],"yother");a.slot=1;keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[1],"other")
  }
  function test_crossRun(){
    reset("abc **bold** def")
    a.select(1,6);keyClick(Qt.Key_Delete);wait(90)
    compare(db.drafts[0],"a**ld** def")
    keyClick(Qt.Key_Z,Qt.ControlModifier)
    a.select(6,10);keyClick(Qt.Key_Delete);wait(90)
    compare(db.drafts[0],"abc **bo**ef")
  }
  function test_code(){
    reset("```\n### title\n|a|b|\n|---|---|\n- **literal**\n```")
    compare(a.plain(),db.drafts[0]);verify(!a.text.includes("<table"))
  }
  function test_repeated(){
    reset("سلام سلام سلام")
    a.cursorPosition=4;keyClick(Qt.Key_Space)
    compare(db.drafts[0],"سلام  سلام سلام")
    keyClick(Qt.Key_Z,Qt.ControlModifier);compare(db.drafts[0],"سلام سلام سلام")
  }
  function test_wrapped(){
    reset("این یه تست طولانیه ".repeat(20))
    a.cursorPosition=a.length;keyClick(Qt.Key_Up)
    verify(a.cursorPosition>0 && a.cursorPosition<a.length)
    a.cursorPosition=1; keyClick(Qt.Key_Up); compare(a.cursorPosition,0)
    keyClick(Qt.Key_Down,Qt.ShiftModifier);verify(a.selectedText.length>0)
  }
  function test_undoAfterRemoval(){
    reset("");a.slot=1;keyClick(Qt.Key_X)
    db.removeEmpty(0);a.slot=0
    keyClick(Qt.Key_Z,Qt.ControlModifier); compare(db.drafts[0],"other")
  }
  function test_headingTyping(){
    reset("### ");a.cursorPosition=a.length
    keyClick(Qt.Key_A);keyClick(Qt.Key_B);keyClick(Qt.Key_C);wait(120)
    compare(db.drafts[0],"### abc");compare(a.plain(),"abc")
  }
  function test_add(){
   db.add(true,false);verify(db.info[2].prompt);db.add(false,true);verify(db.info[3].pinned)
   db.removeEmpty(2);verify(db.info[2].pinned)
  }
  function test_copyUsesLatestSource(){
    verify(db.assignCopyKey(0,"E"))
    compare(db.copyText("E"),sample)
    a.cursorPosition=a.length
    keyClick(Qt.Key_X)
    compare(db.copyText("E"),sample+"x")
    keyClick(Qt.Key_Z,Qt.ControlModifier)
    db.change(0,"locked",true)
    db.change(0,"pinned",true)
    compare(db.copyText("E"),sample)
  }
  function test_existingBindings(){
    db.busyKeys=CopyKeys.conflicts([
      {modmask:64,key:"e",description:"File manager"},
      {modmask:64,keycode:27,description:"Custom"},
      {modmask:64,keycode:29,description:"OmaNote copy Y"},
      {modmask:64,key:"y",submap:"resize"},
      {modmask:68,keycode:30}
    ])
    compare(db.busyKeys.join(""),"ER")
    verify(!db.assignCopyKey(1,"E"))
    verify(!db.assignCopyKey(1,"R"))
    verify(db.assignCopyKey(1,"Y"))
    verify(db.assignCopyKey(1,"U"))
    db.busyKeys=["U"]
    verify(db.assignCopyKey(1,""))
    compare(db.ownerOf("U"),-1)
  }
  function test_copyReassignAndRelease(){
    verify(db.assignCopyKey(0,"R"))
    verify(db.assignCopyKey(1,"U"))
    verify(!db.assignCopyKey(1,"R"))
    compare(db.copyText("R"),sample)
    compare(db.copyText("U"),"other")
    verify(db.assignCopyKey(1,"R",0))
    compare(db.copyText("R"),"other")
    compare(db.ownerOf("U"),-1)
    compare(db.drafts[0],sample)
    verify(db.assignCopyKey(1,""))
    compare(db.copyText("R"),"")
    compare(db.drafts[1],"other")
  }
  function test_copyFollowsNote(){
    reset("")
    verify(db.assignCopyKey(1,"Y"))
    verify(db.assignCopyKey(0,"E"))
    compare(db.copyText("E"),"")
    db.removeEmpty(0)
    compare(db.ownerOf("E"),-1)
    compare(db.ownerOf("Y"),0)
    compare(db.copyText("Y"),"other")
    verify(!db.assignCopyKey(0,"X"))
    compare(db.copyText("X"),"")
  }
 }
}
