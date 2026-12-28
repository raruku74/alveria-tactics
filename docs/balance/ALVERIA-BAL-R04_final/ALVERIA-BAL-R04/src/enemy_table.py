"""汎用敵のひな形の元表（anchors.json）と、兵種→型の対応。能力の並びは hp,str,mag,skl,spd,lck,def,res。"""
import json,os
S=('hp','str','mag','skl','spd','lck','def','res')
def load(p=None):
    d=json.load(open(p or os.path.join(os.path.dirname(os.path.abspath(__file__)),'anchors.json'))); return {k:dict(v,rows=tuple(tuple(v['rows'][str(l)]) for l in LV)) for k,v in d.items()}
LV=(1,10,14,15,20,29,30,35,40)
A=load()
CLASS_MAP={}
def m(tpl,*cs):
    for c in cs: CLASS_MAP[c]=tpl
m('sword','lord','mercenary','master_lord','spell_fencer','hero','ranger','conqueror_king','saint_king','spellblade','champion','commando_general','marine','admiral','heihosha','naval_warrior','naval_captain','naval_general')
m('swift_sword','myrmidon','samurai','swordmaster','kengo','sword_saint','sword_saint_east')
m('lance','soldier','halberdier','holy_lancer','naginata_warrior','basara','lance_saint_east')
m('axe','fighter','pirate','warrior','berserker','axe_hero','warmaster','engineer','siege_engineer','builder','master_builder','master_siege_engineer')
m('fist','brawler','grappler','monk_fighter','master_monk')
m('armor','armor_knight','general','shield_bearer','marshal','fortress_knight','general_or_captain_provisional')
m('cavalry','cavalier','paladin','gold_knight')
m('horse_archer','light_cavalry','bow_knight','nomad_cavalry','silver_cavalier','steppe_general')
m('heavy_cavalry','great_knight','heavy_cavalry_general')
m('pegasus','pegasus_knight','falcon_knight','dark_pegasus','divine_pegasus','night_sky_knight')
m('dragon','dragon_knight','dragon_master','revenant_knight','divine_dragon_knight','black_wing_knight')
m('bow','archer','sniper','divine_archer','yumi_archer','yumi_warrior','bow_saint_east')
m('crossbow','crossbowman','heavy_crossbow_general')
m('mage','mage','sage','mage_knight','dark_knight')
m('mage_elite','great_sage')
m('dark_mage','dark_mage','sorcerer','druid')
m('thief','thief','rogue','assassin','trickster','spy','phantom_blade')
m('hidden','shinobi','jonin','tomishu','kage_leader')
m('staff','cleric','troubadour','bishop','battle_monk','valkyrie','saint','crusader','holy_knight','dancer')
