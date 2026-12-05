"""Corrige únicamente el texto de solicitudes demo abiertas; preserva requisitos.

Uso: credenciales DEMO_ADMIN_EMAIL/PASSWORD, --api-url, --state-file privado y
--apply para aplicar. Las solicitudes cerradas o acordadas conservan su historial.
"""
import argparse
import json
import os
from pathlib import Path
from populate_sprint4_demo import API
from populate_decision_demo import REQUEST_TITLES, demo_request


def clarify(api, state_file, apply=False):
    rows = api.call('/api/bolsa/solicitudes', tid='all')
    targets = [r for r in rows if demo_request(r) and r['estado']=='Abierta' and r['titulo']!=REQUEST_TITLES[r['operacion']]]
    if not apply: return {'pendientes':len(targets),'aplicar':False}
    if targets and not state_file.exists():
        state_file.write_text(json.dumps(targets, ensure_ascii=False, indent=2), encoding='utf8')
    for row in targets:
        result = api.call('/api/bolsa/solicitudes/'+str(row['id']), tid=row['id_tenant'], method='PUT',
            body={'accion':'editar','version':row['version'],'titulo':REQUEST_TITLES[row['operacion']],
                  'descripcion':'Recibimos propuestas de inmuebles disponibles que cumplan la operación solicitada. Comparte las características y las condiciones de colaboración. Solicitud de demostración [DEMO DEC].'})
        for key in ['operacion','presupuesto','zona','habitaciones','estado','id_tenant']:
            assert result[key]==row[key], 'Los requisitos y el estado deben conservarse.'
    return {'titulos_actualizados':len(targets),'requisitos_conservados':True}


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--api-url',required=True);parser.add_argument('--state-file',type=Path,required=True);parser.add_argument('--apply',action='store_true');args=parser.parse_args()
    if not args.state_file.resolve().is_relative_to((Path(__file__).resolve().parents[1]/'backend/.venv').resolve()):
        parser.error('Guarda el estado previo en backend/.venv, fuera de Git.')
    api=API(args.api_url).login(os.environ['DEMO_ADMIN_EMAIL'],os.environ['DEMO_ADMIN_PASSWORD'])
    if api.call('/users/me')['id_rol']!=1:raise RuntimeError('Se requiere la cuenta administradora SaaS.')
    print(json.dumps(clarify(api,args.state_file,args.apply)))
