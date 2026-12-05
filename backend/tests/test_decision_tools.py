from uuid import uuid4
from decimal import Decimal
import pytest
from .conftest import headers
from database import models as m
from decision_tools import Environment, Investment, profitability, distance

BASE = dict(nombre='Escenario base', precio='100000', compra_gastos='3000', reforma='2000', alquiler_mensual='700', gastos_anuales='600', mantenimiento_anual='400', vacancia_meses='1', administracion_pct='5')


def test_sync_validation_is_readable_and_does_not_consume_receipt(api):
    client,_=api
    command={'uuid':str(uuid4()),'metodo':'POST','ruta':'/api/decisiones/escenarios','datos':{**BASE,'nombre':'   ','precio':0}}
    r=client.post('/api/servicios/sync',headers=headers(),json=command)
    assert r.status_code==422
    errors=r.json()['detail']
    assert isinstance(errors,list) and any('nombre' in e['msg'] and 'obligatorio' in e['msg'] for e in errors)
    assert 'input_value' not in r.text and all(set(e)=={'loc','msg','type'} for e in errors)
    assert client.get('/api/decisiones/escenarios',headers=headers()).json()==[]
    command['datos']=BASE
    assert client.post('/api/servicios/sync',headers=headers(),json=command).status_code==200


def test_environment_fails_over_without_storing_partial_or_invalid_services(monkeypatch):
    import io, json
    from types import SimpleNamespace
    from decision_tools import environment_data, OVERPASS_ENDPOINTS
    calls=[]
    responses=[{'remark':'runtime error: Query timed out', 'elements':[]}, {'elements':[
        {'type':'node','id':1,'lat':-17.73,'lon':-63.175,'tags':{'amenity':'hospital','name':'Hospital de prueba'}},
        {'type':'node','id':2,'lat':-18.73,'lon':-63.175,'tags':{'shop':'supermarket'}},
        {'type':'node','id':3,'lat':float('nan'),'lon':-63.175,'tags':{'amenity':'hospital'}},
        {'type':'node','id':4,'lat':-17.73,'lon':-63.175,'tags':{'amenity':'restaurant'}},
    ]}]
    def remote(request,timeout):
        calls.append((request.full_url,timeout))
        return io.BytesIO(json.dumps(responses.pop(0)).encode())
    monkeypatch.setattr('urllib.request.urlopen',remote)
    result=environment_data(SimpleNamespace(latitud=-17.73,longitud=-63.175))
    assert [u for u,_ in calls]==list(OVERPASS_ENDPOINTS)
    assert sum(t for _,t in calls)<=60
    assert result['proveedor']==OVERPASS_ENDPOINTS[1]
    assert len(result['servicios'])==1 and result['servicios'][0]['categoria']=='hospitales'


def test_environment_provider_failure_preserves_previous_download(api,monkeypatch):
    import io
    client,factory=api
    cached={'servicios':[], 'latitud':-17.73,'longitud':-63.175,'actualizado_en':'2020-01-01T00:00:00+00:00'}
    with factory() as db:
        db.add_all([m.Caracteristica(id_propiedad=1,nombre='Latitud',valor='-17.73'), m.Caracteristica(id_propiedad=1,nombre='Longitud',valor='-63.175')])
        db.add(Environment(id_propiedad=1,datos=cached));db.commit()
    monkeypatch.setattr('urllib.request.urlopen',lambda *args,**kwargs:io.BytesIO(b'<html>provider unavailable</html>'))
    r=client.post('/api/decisiones/entorno/1/actualizar',headers=headers(),json={})
    assert r.status_code==503
    assert client.get('/api/decisiones/datos',headers=headers()).json()['entornos']['1']==cached


def test_shared_public_points_fallback_is_partial_and_never_exposes_other_company_data(api,monkeypatch):
    from fastapi import HTTPException
    from decision_tools import now
    client,factory=api
    with factory() as db:
        db.add_all([m.Caracteristica(id_propiedad=1,nombre='Latitud',valor='-17.73'), m.Caracteristica(id_propiedad=1,nombre='Longitud',valor='-63.175')])
        db.add(Environment(id_propiedad=3,datos={'fuente':'OpenStreetMap','actualizado_en':now(),
            'direccion_privada':'No copiar', 'servicios':[
                {'id':'node/100','nombre':'Hospital público','categoria':'hospitales','latitud':-17.731,'longitud':-63.175,'id_propiedad':3},
                {'id':'node/100','nombre':'Hospital público','categoria':'hospitales','latitud':-17.731,'longitud':-63.175},
                {'id':'node/101','nombre':'Muy lejos','categoria':'hospitales','latitud':0,'longitud':0},
            ]}));db.commit()
    def unavailable(_):raise HTTPException(503,'Proveedor no disponible')
    monkeypatch.setattr('decision_tools.environment_data',unavailable)
    r=client.post('/api/decisiones/entorno/1/actualizar',headers=headers(),json={})
    assert r.status_code==200,r.text
    assert r.json()['parcial'] is True and len(r.json()['servicios'])==1
    assert 100<=r.json()['servicios'][0]['distancia_m']<=120
    assert 'id_propiedad' not in r.json()['servicios'][0] and 'direccion_privada' not in r.json()
    assert set(client.get('/api/decisiones/datos',headers=headers()).json()['entornos'])=={'1'}
    # La copia parcial no bloquea una consulta nueva durante 24 horas.
    monkeypatch.setattr('decision_tools.environment_data',lambda _:dict(servicios=[],fuente='OpenStreetMap',actualizado_en=now(),latitud=-17.73,longitud=-63.175))
    r=client.post('/api/decisiones/entorno/1/actualizar',headers=headers(),json={})
    assert r.status_code==200 and not r.json().get('parcial')


def test_profitability_and_edge_cases():
    r = profitability(Investment(**BASE))
    assert r['inversion'] == 105000 and r['ingresos_anuales'] == 7700
    assert r['neto_anual'] == 6315 and r['rentabilidad_neta_pct'] == 6.01
    assert r['recuperacion_anos'] == 16.63
    for extra in [dict(vacancia_meses='12'), dict(alquiler_mensual='0'), dict(administracion_pct='100')]:
        r = profitability(Investment(**{**BASE, **extra}))
        assert r['recuperacion_anos'] is None and r['neto_anual'] <= 0
    with pytest.raises(ValueError): Investment(**{**BASE, 'precio':'NaN'})
    with pytest.raises(ValueError): Investment(**{**BASE, 'vacancia_meses':'13'})
    with pytest.raises(ValueError): Investment(**{**BASE, 'nombre':'   '})


def test_bundle_scope_comparison_and_environment(api):
    client, factory = api
    with factory() as db:
        db.add_all([m.Caracteristica(id_propiedad=1,nombre='Superficie',valor='100'), m.Caracteristica(id_propiedad=2,nombre='Superficie',valor='200')])
        db.add(Environment(id_propiedad=3,datos={'servicios':[{'nombre':'Solo empresa 2'}]})); db.commit()
    b=client.get('/api/decisiones/datos',headers=headers()).json()
    assert len(b['propiedades'])==2 and b['entornos']=={}
    assert len(client.get('/api/decisiones/datos',headers={**headers('super',None),'X-Tenant-Scope':'all'}).json()['propiedades'])==3
    r=client.post('/api/decisiones/comparar',headers=headers(),json={'ids':[1,2], 'prioridades':{'precio':10,'superficie':0,'ubicacion':0,'caracteristicas':0}})
    assert r.status_code==200 and r.json()['recomendacion_id']==1
    r=client.post('/api/decisiones/comparar',headers=headers(),json={'ids':[1,2], 'prioridades':{'precio':0,'superficie':10,'ubicacion':0,'caracteristicas':0}})
    assert r.json()['recomendacion_id']==2
    for ids,status in [([1,3],404),([1,1],422),([1],422),([1,2,3,4,5],422)]:
        assert client.post('/api/decisiones/comparar',headers=headers(),json={'ids':ids}).status_code==status
    assert client.post('/api/decisiones/entorno/3/actualizar',headers=headers(),json={}).status_code==404
    assert client.post('/api/decisiones/entorno/1/actualizar',headers=headers(),json={}).status_code==422
    assert round(distance(0,0,0,1))==111195


def test_personal_scenarios_sync_receipt_and_conflict(api):
    client,_=api
    cmd={'uuid':str(uuid4()),'metodo':'POST','ruta':'/api/decisiones/escenarios','datos':BASE}
    r=client.post('/api/servicios/sync',headers=headers(),json=cmd)
    assert r.status_code==200,r.text
    item=r.json()
    assert client.post('/api/servicios/sync',headers=headers(),json=cmd).json()['id']==item['id']
    assert len(client.get('/api/decisiones/escenarios',headers=headers()).json())==1
    assert client.get('/api/decisiones/escenarios',headers=headers('agent1',1)).json()==[]
    edit={**BASE,'alquiler_mensual':'800','version':1}
    assert client.put(f"/api/decisiones/escenarios/{item['id']}",headers=headers(),json=edit).json()['version']==2
    r=client.put(f"/api/decisiones/escenarios/{item['id']}",headers=headers(),json=edit)
    assert r.status_code==409 and r.json()['detail']['servidor']['version']==2
    assert client.delete(f"/api/decisiones/escenarios/{item['id']}?version=2",headers=headers('agent1',1)).status_code==404
    cmd={'uuid':str(uuid4()),'metodo':'PUT','ruta':'/api/decisiones/preferencias','datos':{'hospitales':9,'version':0}}
    assert client.post('/api/servicios/sync',headers=headers(),json=cmd).json()['version']==1
    assert client.post('/api/servicios/sync',headers=headers(),json=cmd).json()['version']==1
    assert client.put('/api/decisiones/preferencias',headers=headers(),json={'version':0}).status_code==409
    assert client.get('/api/decisiones/datos',headers=headers()).json()['preferencias']['hospitales']==9


def request_and_offer(client):
    request=client.post('/api/bolsa/solicitudes',headers=headers(),json=dict(titulo='Buscar casa familiar',descripcion='Casa para una familia, sin datos personales.',operacion='Venta',presupuesto='5000',zona='',habitaciones=0)).json()
    offer=client.post('/api/bolsa/propuestas',headers=headers('admin2',2),json=dict(id_solicitud=request['id'],id_propiedad=3,mensaje='Ofrecemos esta casa disponible.',comision_total_pct='3',reparto_solicitante_pct='40'))
    assert offer.status_code==200,offer.text
    return request,offer.json()


def test_marketplace_two_party_agreement_and_permissions(api):
    client,_=api
    request,offer=request_and_offer(client)
    assert offer['reparto_oferente_pct']==60
    assert client.get('/api/bolsa/solicitudes',headers=headers('client1',1)).status_code==403
    assert client.get('/api/bolsa/propuestas',headers=headers('client1',1)).status_code==403
    assert len(client.get('/api/bolsa/solicitudes',headers=headers('admin2',2)).json())==1
    path=f"/api/bolsa/propuestas/{offer['id']}"
    assert client.put(path,headers=headers('admin2',2),json={'accion':'aceptar','version':1}).status_code==409
    assert client.put(path,headers=headers(),json={'accion':'confirmar','version':1}).status_code==409
    assert client.put(path,headers=headers(),json={'accion':'aceptar','version':1}).json()['estado']=='Aceptada'
    assert client.put(path,headers=headers(),json={'accion':'aceptar','version':1}).status_code==409
    assert client.put(path,headers=headers('admin2',2),json={'accion':'confirmar','version':2}).json()['estado']=='Acordada'
    assert client.get('/api/bolsa/solicitudes',headers=headers()).json()[0]['estado']=='Acordada'
    assert client.put(path,headers=headers('admin2',2),json={'accion':'retirar','version':3}).status_code==409
    assert client.get('/gestion_contractual/contratos',headers=headers()).json()==[]


def test_marketplace_revalidates_property_and_closing(api):
    client,factory=api
    request,offer=request_and_offer(client)
    with factory() as db:
        db.get(m.Propiedad,3).precio=Decimal('3500');db.commit()
    assert client.get('/api/bolsa/propuestas',headers=headers()).json()[0]['requiere_actualizacion'] is True
    path=f"/api/bolsa/propuestas/{offer['id']}"
    assert client.put(path,headers=headers(),json={'accion':'aceptar','version':1}).status_code==409
    assert client.put(f"/api/bolsa/solicitudes/{request['id']}",headers=headers(),json={'accion':'cerrar','version':1}).status_code==200
    assert client.get('/api/bolsa/propuestas',headers=headers()).json()[0]['estado']=='Rechazada'
    assert client.get('/api/bolsa/propuestas',headers=headers()).json()[0]['requiere_actualizacion'] is False


def test_request_text_edit_is_owned_versioned_idempotent_and_preserves_terms(api):
    client,_=api
    request,offer=request_and_offer(client)
    path=f"/api/bolsa/solicitudes/{request['id']}"
    edit={'accion':'editar','version':1,'titulo':'Casa para comprar con espacios familiares','descripcion':'Buscamos una casa disponible para nuestro cliente; recibimos propuestas de colaboración.'}
    assert client.put(path,headers=headers('admin2',2),json=edit).status_code==404
    assert client.put(path,headers=headers('client1',1),json=edit).status_code==403
    assert client.put(path,headers=headers(),json={**edit,'titulo':'   '}).status_code==422
    command={'uuid':str(uuid4()),'metodo':'PUT','ruta':path,'datos':edit,'version':1}
    r=client.post('/api/servicios/sync',headers=headers(),json=command)
    assert r.status_code==200,r.text
    saved=r.json()
    assert saved['version']==2 and saved['titulo']==edit['titulo'] and saved['descripcion']==edit['descripcion']
    for key in ['operacion','presupuesto','zona','habitaciones','estado','id_tenant']:
        assert saved[key]==request[key]
    assert client.post('/api/servicios/sync',headers=headers(),json=command).json()['version']==2
    assert client.put(path,headers=headers(),json=edit).status_code==409
    assert saved['historial'][-1]['accion']=='Título y descripción actualizados'
    # Cambiar únicamente el texto no invalida una propuesta ni su comisión.
    offer_path=f"/api/bolsa/propuestas/{offer['id']}"
    assert client.put(offer_path,headers=headers(),json={'accion':'aceptar','version':1}).json()['estado']=='Aceptada'
    assert client.put(offer_path,headers=headers('admin2',2),json={'accion':'confirmar','version':2}).json()['estado']=='Acordada'
    assert client.put(path,headers=headers(),json={**edit,'version':3}).status_code==422


def test_required_fields_are_readable(api):
    client,_=api
    r=client.post('/api/decisiones/escenarios',headers=headers(),json={**BASE,'nombre':'   '})
    assert r.status_code==422 and 'vacío' in r.json()['detail'][0]['msg']
    r=client.post('/api/bolsa/solicitudes',headers=headers(),json={})
    assert r.status_code==422 and 'obligatorio' in r.json()['detail'][0]['msg']


def test_agreement_refetches_version_after_waiting_for_request_lock(api):
    """Reproduce en PostgreSQL una aceptación concurrente mientras espera el lock."""
    import threading
    from concurrent.futures import ThreadPoolExecutor
    from sqlalchemy import event
    from decision_tools import Request, Offer
    client,factory=api
    engine=factory.kw['bind']
    if engine.dialect.name!='postgresql':pytest.skip('Requiere bloqueos reales de PostgreSQL.')
    request,offer=request_and_offer(client)
    waiting=threading.Event()
    def observe(_conn,_cursor,statement,_params,_context,_many):
        if 'bolsa_solicitud' in statement and 'FOR UPDATE' in statement:waiting.set()
    with factory() as first:
        first.query(Request).filter_by(id=request['id']).with_for_update().one()
        o=first.get(Offer,offer['id']);o.version=2;o.estado='Aceptada'
        event.listen(engine,'before_cursor_execute',observe)
        try:
            with ThreadPoolExecutor(max_workers=1) as pool:
                response=pool.submit(client.put,f"/api/bolsa/propuestas/{o.id}",headers=headers(),json={'accion':'aceptar','version':1})
                blocked=waiting.wait(10)
                first.commit()
                result=response.result(timeout=20)
        finally:
            event.remove(engine,'before_cursor_execute',observe)
    assert blocked
    assert result.status_code==409 and result.json()['detail']['servidor']['version']==2
