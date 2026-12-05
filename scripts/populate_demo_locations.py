"""Completa solo coordenadas ausentes y descarga entornos reales por API.

Las ubicaciones añadidas son ejemplos de Santa Cruz, identificados en la ficha.
Requiere DEMO_ADMIN_EMAIL/PASSWORD; --apply modifica datos. El estado previo se
guarda obligatoriamente fuera de Git en backend/.venv para poder revisarlo.
"""
import argparse
import json
import math
import os
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path

from populate_sprint4_demo import API

MARKER = 'Ubicación de demostración'


def valid_location(prop):
    lat, lon = prop.get('latitud'), prop.get('longitud')
    return (isinstance(lat, (int, float)) and isinstance(lon, (int, float))
            and math.isfinite(lat) and math.isfinite(lon)
            and -85 <= lat <= 85 and -180 <= lon <= 180)


def populate(api, state_file, apply=False):
    bundle = api.call('/api/decisiones/datos', tid='all')
    missing = [p for p in bundle['propiedades'] if not valid_location(p)]
    result = {'propiedades': len(bundle['propiedades']), 'sin_ubicacion': len(missing), 'ubicaciones_agregadas': 0}
    if not apply:
        return {**result, 'aplicar': False}
    state = json.loads(state_file.read_text(encoding='utf8')) if state_file.exists() else {'originales': {}}
    companies = sorted({p['id_tenant'] for p in missing})
    for tid in companies:
        records = {p['id_propiedad']: p for p in api.call('/modulo_inmuebles/propiedades', tid=tid)}
        for prop in [p for p in missing if p['id_tenant'] == tid]:
            ident = prop['id']
            # Volver a consultar las coordenadas evita reemplazar una ubicación
            # completada por el usuario entre la vista previa y esta ejecución.
            current_bundle = api.call('/api/decisiones/datos', tid=tid)
            current = next(p for p in current_bundle['propiedades'] if p['id'] == ident)
            if valid_location(current):
                continue
            original = records[ident]
            state['originales'].setdefault(str(ident), original)
            state_file.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf8')
            # Distribución reproducible en el centro urbano; no es geocodificación.
            lat = round(-17.7833 + ((ident - 1) % 5 - 2) * .0015, 6)
            lon = round(-63.1821 + ((ident - 1) // 5 % 5 - 2) * .0015, 6)
            body = {k: original[k] for k in ('id_propietario', 'id_agente', 'titulo', 'direccion', 'precio', 'tipo_operacion')}
            body['caracteristicas'] = [
                {'nombre': 'Latitud', 'valor': str(lat)},
                {'nombre': 'Longitud', 'valor': str(lon)},
                {'nombre': MARKER, 'valor': 'Santa Cruz: coordenadas aproximadas para pruebas; no es la ubicación real.'},
            ]
            api.call(f'/modulo_inmuebles/propiedades/{ident}', body=body, tid=tid, method='PUT')
            after = api.call('/api/decisiones/datos', tid=tid)
            saved = next(p for p in after['propiedades'] if p['id'] == ident)
            assert saved['latitud'] == lat and saved['longitud'] == lon
            result['ubicaciones_agregadas'] += 1
            print(json.dumps({'ubicacion_completada': ident, 'inmobiliaria': tid}), flush=True)
    bundle = api.call('/api/decisiones/datos', tid='all')
    pending = [p for p in bundle['propiedades'] if valid_location(p) and str(p['id']) not in bundle['entornos']]

    def download(prop):
        try:
            data = api.call(f"/api/decisiones/entorno/{prop['id']}/actualizar", body={}, tid=prop['id_tenant'], method='POST')
            return {'inmueble': prop['id'], 'servicios': len(data['servicios']), 'parcial': bool(data.get('parcial'))}
        except RuntimeError as error:
            return {'inmueble': prop['id'], 'error': str(error)}

    downloads = []
    with ThreadPoolExecutor(max_workers=2) as pool:
        for task in as_completed([pool.submit(download, p) for p in pending]):
            entry = task.result(); downloads.append(entry)
            print(json.dumps({'entorno': entry}), flush=True)
    state['descargas'] = downloads
    state_file.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding='utf8')
    final = api.call('/api/decisiones/datos', tid='all')
    result.update(con_ubicacion=sum(valid_location(p) for p in final['propiedades']),
                  entornos_descargados=len(final['entornos']),
                  errores_descarga=sum('error' in d for d in downloads))
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--api-url', required=True)
    parser.add_argument('--state-file', type=Path, required=True)
    parser.add_argument('--apply', action='store_true')
    args = parser.parse_args()
    private = (Path(__file__).resolve().parents[1] / 'backend/.venv').resolve()
    if not args.state_file.resolve().is_relative_to(private):
        parser.error('Guarda el estado previo en backend/.venv, fuera de Git.')
    api = API(args.api_url).login(os.environ['DEMO_ADMIN_EMAIL'], os.environ['DEMO_ADMIN_PASSWORD'])
    if api.call('/users/me')['id_rol'] != 1:
        raise RuntimeError('Se requiere la cuenta SaaS administradora.')
    print(json.dumps(populate(api, args.state_file, args.apply)))
