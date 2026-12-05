"""Decisiones inmobiliarias y colaboración voluntaria entre empresas.

Los cálculos son reproducibles, los datos ausentes nunca se inventan y los
acuerdos requieren confirmación de ambas inmobiliarias con control de versión.
"""
import math
import logging
from datetime import datetime, timezone
from decimal import Decimal, ROUND_HALF_UP
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, model_validator
from sqlalchemy import Column, Integer, String, JSON, ForeignKey, UniqueConstraint
from sqlalchemy.orm import Session
from database.database import Base, get_db
from database import models as m
from auth import get_current_user, require_staff, is_all_tenants, scope_query
from sprint4_core import numeric, attr
from sprint4_ia import normalizar

router = APIRouter(prefix='/api', tags=['Decisiones y colaboración'])

# Instancias públicas con cobertura mundial y uso permitido en aplicaciones.
# https://wiki.openstreetmap.org/wiki/Overpass_API#Public_Overpass_API_instances
OVERPASS_ENDPOINTS = (
    'https://overpass.private.coffee/api/interpreter',
    'https://maps.vk.com/osm/tools/overpass/api/interpreter',
)


def now():
    return datetime.now(timezone.utc).isoformat()


class Scenario(Base):
    __tablename__ = 'decision_escenario'
    id = Column(Integer, primary_key=True)
    ci_usuario = Column(String(20), ForeignKey('usuario.ci'), nullable=False, index=True)
    alcance = Column(String(30), nullable=False)
    datos = Column(JSON, nullable=False)
    version = Column(Integer, nullable=False, default=1)


class Preference(Base):
    __tablename__ = 'decision_preferencia'
    id = Column(Integer, primary_key=True)
    ci_usuario = Column(String(20), ForeignKey('usuario.ci'), nullable=False)
    alcance = Column(String(30), nullable=False)
    datos = Column(JSON, nullable=False)
    version = Column(Integer, nullable=False, default=1)
    __table_args__ = (UniqueConstraint('ci_usuario', 'alcance'),)


class Environment(Base):
    __tablename__ = 'decision_entorno'
    id_propiedad = Column(Integer, ForeignKey('propiedad.id_propiedad', ondelete='CASCADE'), primary_key=True)
    datos = Column(JSON, nullable=False)


class Request(Base):
    __tablename__ = 'bolsa_solicitud'
    id = Column(Integer, primary_key=True)
    id_tenant = Column(Integer, ForeignKey('tenant.id_tenant'), nullable=False, index=True)
    datos = Column(JSON, nullable=False)
    estado = Column(String(30), nullable=False, default='Abierta')
    version = Column(Integer, nullable=False, default=1)
    historial = Column(JSON, nullable=False, default=list)


class Offer(Base):
    __tablename__ = 'bolsa_propuesta'
    id = Column(Integer, primary_key=True)
    id_solicitud = Column(Integer, ForeignKey('bolsa_solicitud.id'), nullable=False, index=True)
    id_tenant = Column(Integer, ForeignKey('tenant.id_tenant'), nullable=False)
    id_propiedad = Column(Integer, ForeignKey('propiedad.id_propiedad'), nullable=False)
    datos = Column(JSON, nullable=False)
    estado = Column(String(30), nullable=False, default='Propuesta')
    version = Column(Integer, nullable=False, default=1)
    historial = Column(JSON, nullable=False, default=list)


class Input(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra='forbid', allow_inf_nan=False)


class Priorities(Input):
    precio: int = Field(default=5, ge=0, le=10)
    superficie: int = Field(default=3, ge=0, le=10)
    ubicacion: int = Field(default=3, ge=0, le=10)
    caracteristicas: int = Field(default=3, ge=0, le=10)
    zona: str = Field(default='', max_length=150)
    habitaciones: int = Field(default=0, ge=0, le=30)
    garaje: bool = False
    amueblado: bool = False

    @model_validator(mode='after')
    def weights(self):
        if self.precio + self.superficie + self.ubicacion + self.caracteristicas == 0:
            raise ValueError('Asigna importancia a por lo menos un criterio.')
        return self


class Compare(Input):
    ids: list[int] = Field(min_length=2, max_length=4)
    prioridades: Priorities = Field(default_factory=Priorities)

    @model_validator(mode='after')
    def unique(self):
        if len(set(self.ids)) != len(self.ids) or any(i < 1 for i in self.ids):
            raise ValueError('Selecciona entre dos y cuatro inmuebles diferentes.')
        return self


class Investment(Input):
    nombre: str = Field(min_length=3, max_length=120)
    id_propiedad: int | None = Field(default=None, gt=0)
    precio: Decimal = Field(gt=0, le=999999999, decimal_places=2)
    compra_gastos: Decimal = Field(default=0, ge=0, le=999999999, decimal_places=2)
    reforma: Decimal = Field(default=0, ge=0, le=999999999, decimal_places=2)
    alquiler_mensual: Decimal = Field(ge=0, le=9999999, decimal_places=2)
    gastos_anuales: Decimal = Field(default=0, ge=0, le=99999999, decimal_places=2)
    mantenimiento_anual: Decimal = Field(default=0, ge=0, le=99999999, decimal_places=2)
    vacancia_meses: Decimal = Field(default=1, ge=0, le=12, decimal_places=2)
    administracion_pct: Decimal = Field(default=0, ge=0, le=100, decimal_places=2)


class InvestmentEdit(Investment):
    version: int = Field(ge=1)


class EnvironmentPreferences(Input):
    hospitales: int = Field(default=3, ge=0, le=10)
    universidades: int = Field(default=3, ge=0, le=10)
    transporte: int = Field(default=3, ge=0, le=10)
    supermercados: int = Field(default=3, ge=0, le=10)
    radio_m: int = Field(default=2000, ge=200, le=5000)
    version: int = Field(default=0, ge=0)


class SearchRequest(Input):
    titulo: str = Field(min_length=5, max_length=150)
    descripcion: str = Field(min_length=10, max_length=1500)
    operacion: Literal['Venta', 'Alquiler', 'Anticretico']
    presupuesto: Decimal = Field(gt=0, le=999999999, decimal_places=2)
    zona: str = Field(default='', max_length=150)
    habitaciones: int = Field(default=0, ge=0, le=30)


class OfferIn(Input):
    id_solicitud: int = Field(gt=0)
    id_propiedad: int = Field(gt=0)
    mensaje: str = Field(min_length=5, max_length=1500)
    comision_total_pct: Decimal = Field(gt=0, le=100, decimal_places=2)
    reparto_solicitante_pct: Decimal = Field(ge=0, le=100, decimal_places=2)


class Action(Input):
    version: int = Field(ge=1)
    accion: Literal['aceptar', 'confirmar', 'rechazar', 'retirar', 'cerrar']


class RequestAction(Input):
    version: int = Field(ge=1)
    accion: Literal['cerrar', 'editar']
    titulo: str | None = Field(default=None, min_length=5, max_length=150)
    descripcion: str | None = Field(default=None, min_length=10, max_length=1500)

    @model_validator(mode='after')
    def edit_text(self):
        if self.accion == 'editar' and (self.titulo is None or self.descripcion is None):
            raise ValueError('Completa el título y la descripción de la solicitud.')
        return self


def scope(user):
    return 'all' if is_all_tenants(user) else str(user.id_tenant or 0)


def staff(user):
    return user.id_rol in (1, 2) or bool(user.agente)


def properties(db, user):
    q = scope_query(db.query(m.Propiedad), user, m.Propiedad.id_tenant)
    return q if staff(user) else q.filter(m.Propiedad.estado == 'Disponible')


def property_json(p):
    return dict(id=p.id_propiedad, id_tenant=p.id_tenant, titulo=p.titulo,
                inmobiliaria=p.tenant.nombre if p.tenant else '', precio=float(p.precio),
                operacion=p.tipo_operacion, estado=p.estado, direccion=p.direccion,
                zona=attr(p, 'Zona geográfica', 'Zona', default=''),
                superficie=numeric(p, 'Metros Cuadrados', 'Superficie', 'm2', 'Área'),
                habitaciones=p.habitaciones, garaje=p.garaje, amueblado=p.amueblado,
                latitud=p.latitud, longitud=p.longitud,
                caracteristicas=[dict(nombre=c.nombre, valor=c.valor) for c in sorted(p.caracteristicas, key=lambda c: (c.nombre, c.valor))])


def money(n):
    return float(n.quantize(Decimal('.01'), rounding=ROUND_HALF_UP))


def profitability(b):
    investment = b.precio + b.compra_gastos + b.reforma
    income = b.alquiler_mensual * (12 - b.vacancia_meses)
    costs = b.gastos_anuales + b.mantenimiento_anual + income * b.administracion_pct / 100
    net = income - costs
    return dict(moneda='USD', inversion=money(investment), ingresos_anuales=money(income),
                gastos_anuales=money(costs), neto_anual=money(net), neto_mensual=money(net / 12),
                rentabilidad_bruta_pct=money(income / investment * 100),
                rentabilidad_neta_pct=money(net / investment * 100),
                recuperacion_anos=money(investment / net) if net > 0 else None,
                equilibrio_ocupacion_meses=(money((b.gastos_anuales + b.mantenimiento_anual) /
                    (b.alquiler_mensual * (1 - b.administracion_pct / 100)))
                    if b.alquiler_mensual > 0 and b.administracion_pct < 100 else None),
                aviso='Estimación anual sin financiación, revalorización ni venta. Incluye impuestos y seguros en gastos anuales; recuperación simple con flujo constante.')


def compare_rows(rows, b):
    if len({p['operacion'] for p in rows}) != 1:
        raise HTTPException(422, 'Compara inmuebles de la misma operación: venta, alquiler o anticrético.')
    w = b.prioridades
    prices = [p['precio'] for p in rows]
    areas = [p['superficie'] for p in rows if p['superficie'] and p['superficie'] > 0]
    total = w.precio + w.superficie + w.ubicacion + w.caracteristicas
    result = []
    for p in rows:
        reasons = []
        price = (max(prices) - p['precio']) / (max(prices) - min(prices)) if max(prices) != min(prices) else 1
        area = p['superficie'] / max(areas) if areas and p['superficie'] and p['superficie'] > 0 else 0
        location = (1 if normalizar(w.zona) in normalizar(p['zona'] + ' ' + p['direccion']) else 0) if w.zona else 0
        checks = []
        if w.habitaciones: checks.append(p['habitaciones'] is not None and p['habitaciones'] >= w.habitaciones)
        if w.garaje: checks.append(p['garaje'])
        if w.amueblado: checks.append(p['amueblado'])
        features = sum(checks) / len(checks) if checks else 0
        reasons.append(f"Precio publicado: {p['precio']:,.2f} USD ({p['operacion']}).")
        reasons.append(f"Superficie: {p['superficie']} m²." if p['superficie'] else 'Superficie no registrada: no se otorgan puntos por este criterio.')
        reasons.append(('Coincide con la zona priorizada.' if location else 'No coincide con la zona priorizada.') if w.zona else 'Sin zona priorizada: ubicación no otorga puntos.')
        reasons.append(f'Cumple {sum(checks)} de {len(checks)} características solicitadas.' if checks else 'Sin características priorizadas: no se otorgan puntos por este criterio.')
        result.append({**p, 'puntaje': round(100 * (price*w.precio + area*w.superficie + location*w.ubicacion + features*w.caracteristicas) / total, 2), 'explicacion': reasons})
    result.sort(key=lambda p: (-p['puntaje'], p['precio'], p['id']))
    tie = len(result) > 1 and result[0]['puntaje'] == result[1]['puntaje']
    return dict(modo='asistente_multicriterio', resultados=result, recomendacion_id=result[0]['id'],
                explicacion=('Hay un empate; se ordena por precio e identificador. ' if tie else '') +
                f"{result[0]['titulo']} obtiene el mayor ajuste ({result[0]['puntaje']}/100) con tus prioridades. Revisa los criterios y datos ausentes antes de decidir.",
                metodo='Precio relativo menor, superficie relativa mayor, coincidencia de zona y proporción de características. Pesos de 0 a 10; los datos ausentes no reciben puntos.')


def scenario_json(row):
    return {**row.datos, 'id': row.id, 'version': row.version,
            'resultado': profitability(Investment.model_validate(row.datos))}


def preference_row(db, user):
    return db.query(Preference).filter_by(ci_usuario=user.ci, alcance=scope(user)).first()


@router.get('/decisiones/datos')
def bundle(db: Session = Depends(get_db), user=Depends(get_current_user)):
    props = properties(db, user).order_by(m.Propiedad.id_propiedad).all()
    pref = preference_row(db, user)
    ids = [p.id_propiedad for p in props]
    environments = db.query(Environment).filter(Environment.id_propiedad.in_(ids)).all() if ids else []
    coordinates = {p.id_propiedad: (p.latitud, p.longitud) for p in props}
    return dict(propiedades=[property_json(p) for p in props],
                entornos={str(e.id_propiedad): e.datos for e in environments if coordinates[e.id_propiedad] == (e.datos.get('latitud'), e.datos.get('longitud'))},
                preferencias={**(pref.datos if pref else EnvironmentPreferences().model_dump(exclude={'version'})), 'version': pref.version if pref else 0},
                descargado_en=now())


@router.post('/decisiones/comparar')
def compare(b: Compare, db: Session = Depends(get_db), user=Depends(get_current_user)):
    rows = properties(db, user).filter(m.Propiedad.id_propiedad.in_(b.ids)).all()
    if len(rows) != len(b.ids): raise HTTPException(404, 'Algún inmueble ya no está disponible en este alcance.')
    return compare_rows([property_json(p) for p in rows], b)


@router.post('/decisiones/rentabilidad/calcular')
def calculate(b: Investment, user=Depends(get_current_user)):
    return profitability(b)


@router.get('/decisiones/escenarios')
def scenarios(db: Session = Depends(get_db), user=Depends(get_current_user)):
    return [scenario_json(r) for r in db.query(Scenario).filter_by(ci_usuario=user.ci, alcance=scope(user)).order_by(Scenario.id)]


def conflict(row, serializer):
    raise HTTPException(409, {'mensaje': 'La información cambió. Revisa la versión del servidor.', 'servidor': serializer(row)})


@router.post('/decisiones/escenarios')
def save_scenario(b: Investment, db: Session = Depends(get_db), user=Depends(get_current_user)):
    if b.id_propiedad and not properties(db, user).filter(m.Propiedad.id_propiedad == b.id_propiedad).first():
        raise HTTPException(404, 'Inmueble no disponible en este alcance.')
    r = Scenario(ci_usuario=user.ci, alcance=scope(user), datos=b.model_dump(mode='json'))
    db.add(r); db.commit(); db.refresh(r)
    return scenario_json(r)


@router.put('/decisiones/escenarios/{ident}')
def edit_scenario(ident: int, b: InvestmentEdit, db: Session = Depends(get_db), user=Depends(get_current_user)):
    r = db.query(Scenario).filter_by(id=ident, ci_usuario=user.ci, alcance=scope(user)).with_for_update().first()
    if not r: raise HTTPException(404, 'Escenario no encontrado.')
    if r.version != b.version: conflict(r, scenario_json)
    if b.id_propiedad and not properties(db, user).filter(m.Propiedad.id_propiedad == b.id_propiedad).first():
        raise HTTPException(404, 'Inmueble no disponible en este alcance.')
    r.datos = b.model_dump(mode='json', exclude={'version'}); r.version += 1
    db.commit(); return scenario_json(r)


@router.delete('/decisiones/escenarios/{ident}')
def delete_scenario(ident: int, version: int, db: Session = Depends(get_db), user=Depends(get_current_user)):
    r = db.query(Scenario).filter_by(id=ident, ci_usuario=user.ci, alcance=scope(user)).with_for_update().first()
    if not r: raise HTTPException(404, 'Escenario no encontrado.')
    if r.version != version: conflict(r, scenario_json)
    db.delete(r); db.commit(); return {'id': ident, 'eliminado': True}


@router.put('/decisiones/preferencias')
def preferences(b: EnvironmentPreferences, db: Session = Depends(get_db), user=Depends(get_current_user)):
    # Bloqueo de usuario también serializa la primera creación (versión cero).
    db.query(m.Usuario).filter_by(ci=user.ci).with_for_update().first()
    r = preference_row(db, user)
    if (r.version if r else 0) != b.version:
        raise HTTPException(409, {'mensaje': 'Tus preferencias cambiaron.', 'servidor': {**r.datos, 'version': r.version} if r else {'version': 0}})
    if not r:
        r = Preference(ci_usuario=user.ci, alcance=scope(user), version=0); db.add(r)
    r.datos = b.model_dump(exclude={'version'}); r.version += 1
    db.commit(); return {**r.datos, 'version': r.version}


def distance(lat, lon, a, b):
    rad = math.pi / 180
    d = math.sin((a-lat)*rad/2)**2 + math.cos(lat*rad)*math.cos(a*rad)*math.sin((b-lon)*rad/2)**2
    return 6371000 * 2 * math.asin(math.sqrt(min(1, max(0, d))))


def environment_data(p):
    """Overpass público; una consulta explícita por inmueble, cacheada en SQL."""
    import json
    from urllib.request import Request as URLRequest, urlopen
    from urllib.parse import urlencode
    lat, lon = p.latitud, p.longitud
    if lat is None or lon is None or not (-85 <= lat <= 85 and -180 <= lon <= 180):
        raise HTTPException(422, 'Este inmueble no tiene coordenadas válidas. Registra su ubicación para consultar el entorno.')
    query = f'[out:json][timeout:20];(nwr(around:5000,{lat},{lon})[amenity~"^(hospital|university|bus_station)$"];nwr(around:5000,{lat},{lon})[shop=supermarket];node(around:5000,{lat},{lon})[highway=bus_stop];);out center 500;'
    raw = None
    provider = None
    for endpoint in OVERPASS_ENDPOINTS:
        req = URLRequest(endpoint, data=urlencode({'data': query}).encode(), headers={
            'User-Agent': 'Raices-SI2/3.4 (real-estate neighborhood viewer)',
            'Content-Type': 'application/x-www-form-urlencoded', 'Accept': 'application/json'})
        try:
            # Incluye la espera de turno de las instancias públicas. Dos intentos
            # permanecen por debajo del límite de 90 s del cliente móvil.
            with urlopen(req, timeout=28) as response: candidate = json.load(response)
            # Overpass puede devolver HTTP 200 con un error o resultados parciales.
            if not isinstance(candidate, dict) or not isinstance(candidate.get('elements'), list) or candidate.get('remark'):
                raise ValueError('Respuesta incompleta del proveedor')
            raw, provider = candidate, endpoint
            break
        except Exception as error:
            # Solo metadatos técnicos: nunca coordenadas, respuestas ni secretos.
            logging.getLogger(__name__).warning('Entorno: proveedor=%s error=%s estado=%s', endpoint, type(error).__name__, getattr(error, 'code', '-'))
    if raw is None:
        raise HTTPException(503, 'OpenStreetMap no está disponible. Puedes consultar la última descarga si existe y volver a intentar luego.') from None
    pois = []
    for e in raw.get('elements', []):
        if not isinstance(e, dict) or not isinstance(e.get('tags', {}), dict): continue
        tags, center = e.get('tags', {}), e.get('center', e)
        if not isinstance(center, dict): continue
        a, b = center.get('lat'), center.get('lon')
        if not isinstance(a, (float, int)) or not isinstance(b, (float, int)) or not math.isfinite(a) or not math.isfinite(b) or not (-90 <= a <= 90 and -180 <= b <= 180): continue
        if e.get('type') not in ('node', 'way', 'relation') or not isinstance(e.get('id'), int): continue
        if distance(lat, lon, a, b) > 5000: continue
        if tags.get('amenity') not in ('hospital', 'university', 'bus_station') and tags.get('shop') != 'supermarket' and tags.get('highway') != 'bus_stop': continue
        category = 'hospitales' if tags.get('amenity') == 'hospital' else 'universidades' if tags.get('amenity') == 'university' else 'supermercados' if tags.get('shop') == 'supermarket' else 'transporte'
        pois.append(dict(id=f"{e['type']}/{e['id']}", nombre=tags.get('name') or 'Sin nombre en OpenStreetMap', categoria=category, latitud=a, longitud=b, distancia_m=round(distance(lat, lon, a, b)), url=f"https://www.openstreetmap.org/{e['type']}/{e['id']}"))
    return dict(servicios=sorted(pois, key=lambda p: p['distancia_m']), fuente='OpenStreetMap', proveedor=provider, fuente_url='https://www.openstreetmap.org/copyright', actualizado_en=now(), radio_m=5000, latitud=lat, longitud=lon, aviso='Distancias en línea recta. La cobertura de OpenStreetMap puede ser incompleta; no representa tiempos de viaje.')


def nearby_cached_environment(db, p):
    """Reutiliza únicamente puntos públicos OSM; nunca fichas de otra empresa."""
    points = {}
    current = datetime.now(timezone.utc)
    for row in db.query(Environment).filter(Environment.id_propiedad != p.id_propiedad):
        data = row.datos
        if not isinstance(data, dict) or data.get('fuente') != 'OpenStreetMap' or data.get('parcial') or not isinstance(data.get('servicios'), list): continue
        try:
            updated = datetime.fromisoformat(data['actualizado_en'])
            age = (current-updated).total_seconds()
            if age < 0 or age > 30*86400: continue
        except (KeyError, ValueError, TypeError): continue
        for item in data.get('servicios', []):
            if not isinstance(item, dict): continue
            a, b = item.get('latitud'), item.get('longitud')
            if not isinstance(a, (float, int)) or not isinstance(b, (float, int)) or not math.isfinite(a) or not math.isfinite(b): continue
            if not (-90 <= a <= 90 and -180 <= b <= 180): continue
            ident = str(item.get('id', ''))
            parts = ident.split('/')
            if len(parts) != 2 or parts[0] not in ('node','way','relation') or not parts[1].isdigit(): continue
            if item.get('categoria') not in ('hospitales','universidades','transporte','supermercados'): continue
            meters = distance(p.latitud, p.longitud, a, b)
            if meters > 5000: continue
            if ident in points and points[ident][1] >= updated: continue
            # Lista explícita: no copiar identificadores de inmuebles ni otros
            # metadatos internos de la descarga de origen.
            points[ident] = (dict(id=ident, nombre=str(item.get('nombre') or 'Sin nombre en OpenStreetMap'),
                categoria=item['categoria'], latitud=a, longitud=b, distancia_m=round(meters),
                url='https://www.openstreetmap.org/'+ident), updated)
    if not points: return None
    closest = sorted(points.values(), key=lambda item: item[0]['distancia_m'])[:500]
    return dict(servicios=[item[0] for item in closest], fuente='OpenStreetMap',
        proveedor='descargas_previas', parcial=True, fuente_url='https://www.openstreetmap.org/copyright',
        actualizado_en=min(item[1] for item in closest).isoformat(), radio_m=5000,
        latitud=p.latitud, longitud=p.longitud,
        aviso='El proveedor no respondió. Se muestran servicios de descargas cercanas anteriores; la cobertura es parcial. Distancias en línea recta. Vuelve a consultar con conexión para actualizar.')


@router.post('/decisiones/entorno/{ident}/actualizar')
def refresh_environment(ident: int, db: Session = Depends(get_db), user=Depends(get_current_user)):
    p = properties(db, user).filter(m.Propiedad.id_propiedad == ident).first()
    if not p: raise HTTPException(404, 'Inmueble no encontrado.')
    # Reutiliza datos recientes sin golpear el servicio público repetidamente.
    r = db.get(Environment, ident)
    if r and not r.datos.get('parcial') and r.datos.get('latitud') == p.latitud and r.datos.get('longitud') == p.longitud:
        try:
            if (datetime.now(timezone.utc)-datetime.fromisoformat(r.datos['actualizado_en'])).total_seconds() < 86400:
                return r.datos
        except (ValueError, KeyError): pass
    try:
        data = environment_data(p)
    except HTTPException as error:
        if error.status_code != 503 or (r and not r.datos.get('parcial')): raise
        data = nearby_cached_environment(db, p)
        if data is None: raise
    if not r: r = Environment(id_propiedad=ident); db.add(r)
    r.datos = data; db.commit(); return data


def request_json(r, db):
    t = db.get(m.Tenant, r.id_tenant)
    return {**r.datos, 'id': r.id, 'id_tenant': r.id_tenant, 'inmobiliaria': t.nombre if t else '', 'estado': r.estado, 'version': r.version, 'historial': r.historial}


def offer_json(r, db):
    t = db.get(m.Tenant, r.id_tenant)
    request = db.get(Request, r.id_solicitud)
    current = db.get(m.Propiedad, r.id_propiedad)
    outdated = r.estado in ('Propuesta', 'Aceptada') and (not current or not matches(current, request.datos) or property_json(current) != r.datos['inmueble'])
    return {**r.datos, 'id': r.id, 'id_solicitud': r.id_solicitud, 'id_tenant': r.id_tenant, 'solicitante_tenant': request.id_tenant, 'id_propiedad': r.id_propiedad,
            'inmobiliaria': t.nombre if t else '', 'estado': r.estado, 'version': r.version, 'historial': r.historial, 'requiere_actualizacion': bool(outdated)}


def event(user, action):
    return {'fecha': now(), 'inmobiliaria': user.id_tenant, 'accion': action}


def marketplace_reader(user):
    if not staff(user): raise HTTPException(403, 'La bolsa de colaboración es para personal de las inmobiliarias.')


def matches(p, b):
    return (p.tipo_operacion == b['operacion'] and p.estado == 'Disponible' and float(p.precio) <= float(b['presupuesto'])
            and (not b['habitaciones'] or p.habitaciones is not None and p.habitaciones >= b['habitaciones'])
            and (not b['zona'] or normalizar(b['zona']) in normalizar(str(attr(p, 'Zona geográfica', 'Zona', default='')) + ' ' + p.direccion)))


@router.get('/bolsa/solicitudes')
def requests(db: Session = Depends(get_db), user=Depends(get_current_user)):
    marketplace_reader(user)
    # Publicaciones voluntarias de la bolsa, sin nombre ni datos personales del cliente.
    return [request_json(r, db) for r in db.query(Request).order_by(Request.id.desc())]


@router.get('/bolsa/propuestas')
def offers(db: Session = Depends(get_db), user=Depends(get_current_user)):
    marketplace_reader(user)
    q = db.query(Offer).join(Request, Request.id == Offer.id_solicitud)
    if not is_all_tenants(user): q = q.filter((Offer.id_tenant == user.id_tenant) | (Request.id_tenant == user.id_tenant))
    return [offer_json(r, db) for r in q.order_by(Offer.id.desc())]


@router.post('/bolsa/solicitudes')
def publish(b: SearchRequest, db: Session = Depends(get_db), user=Depends(get_current_user)):
    require_staff(user)
    r = Request(id_tenant=user.id_tenant, datos=b.model_dump(mode='json'), historial=[event(user, 'Solicitud publicada')])
    db.add(r); db.commit(); db.refresh(r); return request_json(r, db)


@router.put('/bolsa/solicitudes/{ident}')
def close_request(ident: int, b: RequestAction, db: Session = Depends(get_db), user=Depends(get_current_user)):
    require_staff(user)
    r = db.query(Request).filter_by(id=ident, id_tenant=user.id_tenant).with_for_update().first()
    if not r: raise HTTPException(404, 'Solicitud no encontrada.')
    if r.version != b.version: conflict(r, lambda x: request_json(x, db))
    if b.accion == 'editar':
        if r.estado != 'Abierta': raise HTTPException(422, 'Solo puedes editar el texto de una solicitud abierta.')
        r.datos = {**r.datos, 'titulo': b.titulo, 'descripcion': b.descripcion}
        r.version += 1
        r.historial = r.historial + [event(user, 'Título y descripción actualizados')]
        db.commit()
        return request_json(r, db)
    if b.accion != 'cerrar' or r.estado != 'Abierta': raise HTTPException(422, 'Solo puedes cerrar una solicitud abierta.')
    r.estado = 'Cerrada'; r.version += 1; r.historial = r.historial + [event(user, 'Solicitud cerrada')]
    for o in db.query(Offer).filter_by(id_solicitud=r.id).all():
        if o.estado in ('Propuesta', 'Aceptada'):
            o.estado = 'Rechazada'; o.version += 1; o.historial = o.historial + [event(user, 'Solicitud cerrada')]
    db.commit(); return request_json(r, db)


@router.post('/bolsa/propuestas')
def propose(b: OfferIn, db: Session = Depends(get_db), user=Depends(get_current_user)):
    require_staff(user)
    r = db.query(Request).filter_by(id=b.id_solicitud).with_for_update().first()
    if not r or r.estado != 'Abierta': raise HTTPException(409, 'La solicitud ya no está abierta.')
    if r.id_tenant == user.id_tenant: raise HTTPException(422, 'Ofrece un inmueble a otra inmobiliaria.')
    p = db.query(m.Propiedad).filter_by(id_propiedad=b.id_propiedad, id_tenant=user.id_tenant).first()
    if not p or not matches(p, r.datos): raise HTTPException(422, 'El inmueble no está disponible o no cumple operación, presupuesto, zona y habitaciones de la solicitud.')
    if db.query(Offer).filter_by(id_solicitud=r.id, id_propiedad=p.id_propiedad).filter(Offer.estado.in_(['Propuesta', 'Aceptada', 'Acordada'])).first():
        raise HTTPException(409, 'Ya existe una propuesta activa para ese inmueble.')
    data = b.model_dump(mode='json', exclude={'id_solicitud', 'id_propiedad'})
    data['reparto_oferente_pct'] = money(100 - b.reparto_solicitante_pct)
    data['inmueble'] = property_json(p)  # fotografía de las condiciones ofrecidas
    o = Offer(id_solicitud=r.id, id_tenant=user.id_tenant, id_propiedad=p.id_propiedad, datos=data, historial=[event(user, 'Propuesta enviada')])
    db.add(o); db.commit(); db.refresh(o); return offer_json(o, db)


@router.put('/bolsa/propuestas/{ident}')
def agreement(ident: int, b: Action, db: Session = Depends(get_db), user=Depends(get_current_user)):
    require_staff(user)
    # Solo leer la FK: cargar aquí la entidad completa dejaría una versión
    # antigua en el identity map mientras se espera el bloqueo de la solicitud.
    initial = db.query(Offer.id_solicitud).filter(Offer.id == ident).first()
    if not initial: raise HTTPException(404, 'Propuesta no encontrada.')
    # Orden único de bloqueo: solicitud y luego propuesta.
    r = db.query(Request).filter_by(id=initial.id_solicitud).with_for_update().first()
    o = db.query(Offer).filter_by(id=ident).with_for_update().first()
    if user.id_tenant not in (r.id_tenant, o.id_tenant): raise HTTPException(404, 'Propuesta no encontrada.')
    if o.version != b.version: conflict(o, lambda x: offer_json(x, db))
    requester = user.id_tenant == r.id_tenant
    transitions = {('aceptar', True, 'Propuesta'): 'Aceptada', ('confirmar', False, 'Aceptada'): 'Acordada',
                   ('rechazar', True, 'Propuesta'): 'Rechazada', ('rechazar', True, 'Aceptada'): 'Rechazada',
                   ('retirar', False, 'Propuesta'): 'Retirada', ('retirar', False, 'Aceptada'): 'Retirada'}
    state = transitions.get((b.accion, requester, o.estado))
    if not state or r.estado != 'Abierta': raise HTTPException(409, 'La acción no corresponde a tu inmobiliaria o al estado actual del acuerdo.')
    if state in ('Aceptada', 'Acordada'):
        p = db.query(m.Propiedad).filter_by(id_propiedad=o.id_propiedad).with_for_update().first()
        if not p or not matches(p, r.datos) or property_json(p) != o.datos['inmueble']:
            raise HTTPException(409, 'El inmueble o sus condiciones cambiaron. Retira la propuesta y envía una nueva para revisar los términos.')
    o.estado = state; o.version += 1; o.historial = o.historial + [event(user, state)]
    if state == 'Acordada':
        r.estado = 'Acordada'; r.version += 1; r.historial = r.historial + [event(user, f'Colaboración acordada: propuesta {o.id}')]
        for other in db.query(Offer).filter(Offer.id_solicitud == r.id, Offer.id != o.id, Offer.estado.in_(['Propuesta', 'Aceptada'])).all():
            other.estado = 'Rechazada'; other.version += 1; other.historial = other.historial + [event(user, 'Otra propuesta fue acordada')]
    db.commit(); return offer_json(o, db)
