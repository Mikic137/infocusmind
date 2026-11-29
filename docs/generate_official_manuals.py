import os
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.oxml import parse_xml, OxmlElement
from docx.oxml.ns import nsdecls, qn

def set_cell_background(cell, fill_hex):
    tcPr = cell._tc.get_or_add_tcPr()
    tcPr.append(parse_xml(f'<w:shd {nsdecls("w")} w:fill="{fill_hex}"/>'))

def set_cell_margins(cell, top=100, bottom=100, left=150, right=150):
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = parse_xml(f'''
        <w:tcMar {nsdecls("w")}>
            <w:top w:w="{top}" w:type="dxa"/>
            <w:bottom w:w="{bottom}" w:type="dxa"/>
            <w:left w:w="{left}" w:type="dxa"/>
            <w:right w:w="{right}" w:type="dxa"/>
        </w:tcMar>
    ''')
    tcPr.append(tcMar)

def add_callout(doc, title, text, callout_type="NOTE"):
    border_color = "1F497D" if callout_type == "NOTE" else ("D97706" if callout_type == "IMPORTANT" else "DC2626")
    bg_color = "F0F4F8" if callout_type == "NOTE" else ("FEF3C7" if callout_type == "IMPORTANT" else "FEE2E2")
    
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    
    cell = table.cell(0, 0)
    cell.width = Inches(6.5)
    set_cell_background(cell, bg_color)
    set_cell_margins(cell, top=120, bottom=120, left=180, right=180)
    
    tcPr = cell._tc.get_or_add_tcPr()
    borders = parse_xml(f'''
        <w:tcBorders {nsdecls("w")}>
            <w:left w:val="single" w:sz="24" w:space="0" w:color="{border_color}"/>
            <w:top w:val="none"/>
            <w:right w:val="none"/>
            <w:bottom w:val="none"/>
        </w:tcBorders>
    ''')
    tcPr.append(borders)
    
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = 1.15
    run_title = p.add_run(f"[{title}] ")
    run_title.bold = True
    run_title.font.name = "Calibri"
    run_title.font.size = Pt(10)
    run_title.font.color.rgb = RGBColor.from_string(border_color)
    
    run_text = p.add_run(text)
    run_text.font.name = "Calibri"
    run_text.font.size = Pt(10)
    run_text.font.color.rgb = RGBColor(51, 51, 51)
    
    p_after = doc.add_paragraph()
    p_after.paragraph_format.space_before = Pt(0)
    p_after.paragraph_format.space_after = Pt(4)

def format_table(table, header_bg="1F497D", alt_bg="F8FAFC"):
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    for i, row in enumerate(table.rows):
        is_header = (i == 0)
        for cell in row.cells:
            set_cell_margins(cell, top=100, bottom=100, left=140, right=140)
            if is_header:
                set_cell_background(cell, header_bg)
                for p in cell.paragraphs:
                    p.paragraph_format.space_before = Pt(2)
                    p.paragraph_format.space_after = Pt(2)
                    for r in p.runs:
                        r.bold = True
                        r.font.name = "Calibri"
                        r.font.size = Pt(10)
                        r.font.color.rgb = RGBColor(255, 255, 255)
            else:
                if i % 2 == 1:
                    set_cell_background(cell, "FFFFFF")
                else:
                    set_cell_background(cell, alt_bg)
                for p in cell.paragraphs:
                    p.paragraph_format.space_before = Pt(2)
                    p.paragraph_format.space_after = Pt(2)
                    for r in p.runs:
                        r.font.name = "Calibri"
                        r.font.size = Pt(9.5)
                        r.font.color.rgb = RGBColor(40, 40, 40)

def add_code_block(doc, code_text):
    table = doc.add_table(rows=1, cols=1)
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    cell = table.cell(0, 0)
    cell.width = Inches(6.5)
    set_cell_background(cell, "0F172A")
    set_cell_margins(cell, top=140, bottom=140, left=180, right=180)
    
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(2)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = 1.15
    run = p.add_run(code_text)
    run.font.name = "Consolas"
    run.font.size = Pt(9)
    run.font.color.rgb = RGBColor(241, 245, 249)
    
    doc.add_paragraph().paragraph_format.space_after = Pt(4)

def setup_headers_and_footers(doc, title):
    section = doc.sections[0]
    section.top_margin = Inches(1)
    section.bottom_margin = Inches(1)
    section.left_margin = Inches(1)
    section.right_margin = Inches(1)
    section.different_first_page_header_footer = True
    
    # Header for regular pages
    header = section.header
    hp = header.paragraphs[0]
    hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
    hrun = hp.add_run(f"InfocusMind v1.1.8 — {title}")
    hrun.font.name = "Calibri"
    hrun.font.size = Pt(8.5)
    hrun.font.color.rgb = RGBColor(140, 140, 140)
    
    # Footer for regular pages
    footer = section.footer
    fp = footer.paragraphs[0]
    fp.alignment = WD_ALIGN_PARAGRAPH.JUSTIFY
    frun1 = fp.add_run("Universidad Politécnica Estatal del Carchi (UPEC)")
    frun1.font.name = "Calibri"
    frun1.font.size = Pt(8.5)
    frun1.font.color.rgb = RGBColor(140, 140, 140)
    
    frun2 = fp.add_run("\t\tManual Oficial")
    frun2.font.name = "Calibri"
    frun2.font.size = Pt(8.5)
    frun2.font.color.rgb = RGBColor(140, 140, 140)

def add_heading_1(doc, text):
    h = doc.add_paragraph()
    h.paragraph_format.space_before = Pt(18)
    h.paragraph_format.space_after = Pt(6)
    h.paragraph_format.keep_with_next = True
    run = h.add_run(text)
    run.font.name = "Calibri"
    run.font.size = Pt(16)
    run.bold = True
    run.font.color.rgb = RGBColor(31, 73, 125) # Navy Blue
    return h

def add_heading_2(doc, text):
    h = doc.add_paragraph()
    h.paragraph_format.space_before = Pt(14)
    h.paragraph_format.space_after = Pt(4)
    h.paragraph_format.keep_with_next = True
    run = h.add_run(text)
    run.font.name = "Calibri"
    run.font.size = Pt(13)
    run.bold = True
    run.font.color.rgb = RGBColor(46, 109, 164) # Medium Blue
    return h

def add_heading_3(doc, text):
    h = doc.add_paragraph()
    h.paragraph_format.space_before = Pt(10)
    h.paragraph_format.space_after = Pt(2)
    h.paragraph_format.keep_with_next = True
    run = h.add_run(text)
    run.font.name = "Calibri"
    run.font.size = Pt(11.5)
    run.bold = True
    run.font.color.rgb = RGBColor(71, 85, 105) # Slate
    return h

def add_p(doc, text, bold_prefix=None, italic=False):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(5)
    p.paragraph_format.line_spacing = 1.15
    if bold_prefix:
        r_pre = p.add_run(bold_prefix)
        r_pre.bold = True
        r_pre.font.name = "Calibri"
        r_pre.font.size = Pt(10.5)
        r_pre.font.color.rgb = RGBColor(40, 40, 40)
    run = p.add_run(text)
    run.font.name = "Calibri"
    run.font.size = Pt(10.5)
    run.italic = italic
    run.font.color.rgb = RGBColor(40, 40, 40)
    return p

def add_bullet(doc, text, bold_prefix=None):
    p = doc.add_paragraph(style='List Bullet')
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(3)
    p.paragraph_format.line_spacing = 1.15
    if bold_prefix:
        r_pre = p.add_run(bold_prefix)
        r_pre.bold = True
        r_pre.font.name = "Calibri"
        r_pre.font.size = Pt(10.5)
        r_pre.font.color.rgb = RGBColor(40, 40, 40)
    run = p.add_run(text)
    run.font.name = "Calibri"
    run.font.size = Pt(10.5)
    run.font.color.rgb = RGBColor(40, 40, 40)
    return p

# -------------------------------------------------------------
# 1. GENERACIÓN DEL MANUAL DE USUARIO
# -------------------------------------------------------------
def generar_manual_usuario(output_path):
    doc = docx.Document()
    setup_headers_and_footers(doc, "Manual de Usuario")
    
    # --- PORTADA FORMAL (ESTÁNDAR IEEE 1063) ---
    p_inst = doc.add_paragraph()
    p_inst.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_inst = p_inst.add_run("UNIVERSIDAD POLITÉCNICA ESTATAL DEL CARCHI\nFACULTAD DE INDUSTRIAS AGROPECUARIAS Y CIENCIAS AMBIENTALES\nCARRERA DE COMPUTACIÓN")
    r_inst.font.name = "Calibri"
    r_inst.font.size = Pt(12)
    r_inst.bold = True
    r_inst.font.color.rgb = RGBColor(70, 70, 70)
    
    doc.add_paragraph().paragraph_format.space_before = Pt(30)
    
    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_title = p_title.add_run("MANUAL DE USUARIO OFICIAL")
    r_title.font.name = "Calibri"
    r_title.font.size = Pt(26)
    r_title.bold = True
    r_title.font.color.rgb = RGBColor(31, 73, 125)
    
    p_sub = doc.add_paragraph()
    p_sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_sub = p_sub.add_run("Sistema de Estudio, Enfoque y Gamificación con Inteligencia Artificial\nInfocusMind — Versión 1.1.8 (Build 9)")
    r_sub.font.name = "Calibri"
    r_sub.font.size = Pt(14)
    r_sub.font.color.rgb = RGBColor(100, 100, 100)
    
    doc.add_paragraph().paragraph_format.space_before = Pt(100)
    
    p_meta = doc.add_paragraph()
    p_meta.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_meta = p_meta.add_run("EQUIPO DE DESARROLLO (AUTORES):\n")
    r_meta.bold = True
    r_meta.font.size = Pt(11)
    
    r_auth = p_meta.add_run("Dylan Cuaces • Patrick Riofrio • Benjamin Valencia • Javier Bolaños\n\n")
    r_auth.font.size = Pt(11)
    r_auth.bold = True
    r_auth.font.color.rgb = RGBColor(31, 73, 125)
    
    r_loc = p_meta.add_run("Tulcán, Carchi — Ecuador\nNoviembre 2026")
    r_loc.font.size = Pt(10.5)
    r_loc.font.color.rgb = RGBColor(120, 120, 120)
    
    doc.add_page_break()
    
    # --- CONTROL DEL DOCUMENTO ---
    add_heading_1(doc, "Control del Documento")
    add_p(doc, "El presente manual ha sido elaborado bajo el estándar IEEE 1063-2001 para la documentación de software de usuario, garantizando la trazabilidad, claridad de procedimientos y exhaustividad de operaciones del sistema InfocusMind.")
    
    tbl_ctrl = doc.add_table(rows=5, cols=2)
    tbl_ctrl.cell(0, 0).paragraphs[0].add_run("Código del Documento:")
    tbl_ctrl.cell(0, 1).paragraphs[0].add_run("IFM-DOC-USR-2026-v1.1.8")
    tbl_ctrl.cell(1, 0).paragraphs[0].add_run("Versión de Software:")
    tbl_ctrl.cell(1, 1).paragraphs[0].add_run("1.1.8 (Código de versión: 9, Android)")
    tbl_ctrl.cell(2, 0).paragraphs[0].add_run("Autores del Proyecto:")
    tbl_ctrl.cell(2, 1).paragraphs[0].add_run("Dylan Cuaces, Patrick Riofrio, Benjamin Valencia, Javier Bolaños")
    tbl_ctrl.cell(3, 0).paragraphs[0].add_run("Institución Patrocinadora:")
    tbl_ctrl.cell(3, 1).paragraphs[0].add_run("Universidad Politécnica Estatal del Carchi (UPEC)")
    tbl_ctrl.cell(4, 0).paragraphs[0].add_run("Estado del Documento:")
    tbl_ctrl.cell(4, 1).paragraphs[0].add_run("Aprobado y Desplegado en Producción")
    format_table(tbl_ctrl)
    
    doc.add_paragraph().paragraph_format.space_after = Pt(10)
    
    # --- ÍNDICE GENERAL ---
    add_heading_1(doc, "Índice de Contenido")
    toc_items = [
        ("1. Introducción al Sistema InfocusMind", "3"),
        ("2. Requisitos de Instalación en Dispositivos Móviles", "4"),
        ("3. Configuración de Permisos de Sistema (Android)", "5"),
        ("4. Guía Operativa de Funcionalidades Principales", "6"),
        ("   4.1. Registro y Autenticación Segura", "6"),
        ("   4.2. Módulo de Misiones y Pomodoro HUD", "6"),
        ("   4.3. Asistente de IA y Zero UI (Voz)", "7"),
        ("   4.4. Modo Launcher Focus (Anti-Distracciones)", "8"),
        ("   4.5. Mapa de Progreso y Árbol de Aprendizaje", "8"),
        ("   4.6. Logros, Rachas y Auditoría de Hábitos", "9"),
        ("5. Sistema de Personalización de Temas Visuales", "10"),
        ("6. Facturación y Suscripción InfocusMind Plus (PayPal)", "11"),
        ("7. Resolución de Problemas Frecuentes (FAQ)", "12")
    ]
    tbl_toc = doc.add_table(rows=len(toc_items), cols=2)
    tbl_toc.alignment = WD_TABLE_ALIGNMENT.CENTER
    for idx, (section_title, page_num) in enumerate(toc_items):
        tbl_toc.cell(idx, 0).paragraphs[0].add_run(section_title)
        tbl_toc.cell(idx, 1).paragraphs[0].add_run(page_num)
        tbl_toc.cell(idx, 1).paragraphs[0].alignment = WD_ALIGN_PARAGRAPH.RIGHT
    format_table(tbl_toc, header_bg="2E6DA4", alt_bg="F1F5F9")
    
    doc.add_page_break()
    
    # --- CUERPO DEL MANUAL ---
    add_heading_1(doc, "1. Introducción al Sistema InfocusMind")
    add_p(doc, "InfocusMind es un ecosistema tecnológico diseñado como respuesta al creciente desafío de la procrastinación, la fatiga cognitiva y la dispersión de atención en estudiantes universitarios. Mediante la sinergia entre Inteligencia Artificial generativa, un entorno de ejecución restrictivo nativo (Launcher) y mecánicas de gamificación inspiradas en videojuegos de rol (RPG), la plataforma transforma las jornadas de estudio en metas tangibles y estructuradas.")
    
    add_heading_2(doc, "Pilares Diferenciadores de la Plataforma")
    add_bullet(doc, " Divide tareas densas o abrumadoras en pasos lógicos de 15 a 45 minutos con tiempos realistas calculados.", bold_prefix="Asistente de Estudio con IA:")
    add_bullet(doc, " Permite dictar objetivos por voz mediante procesamiento de lenguaje natural sin depender del teclado táctil.", bold_prefix="Interfaz Invisible (Zero UI):")
    add_bullet(doc, " Inhabilita el acceso impulsivo a redes sociales y juegos al sustituir temporalmente la pantalla de inicio del teléfono.", bold_prefix="Modo Launcher Focus:")
    add_bullet(doc, " Convierte cada minuto de enfoque real en puntos de experiencia (XP), niveles y medallas de racha de fuego.", bold_prefix="Gamificación de Progreso:")
    add_bullet(doc, " Monitorea en segundo plano el tiempo perdido en apps distractoras como TikTok, YouTube o Instagram durante las sesiones.", bold_prefix="Auditoría de Hábitos:")
    
    add_callout(doc, "NOTA DE PRIVACIDAD", "InfocusMind respeta íntegramente la privacidad del estudiante. El sistema jamás lee mensajes personales, fotografías ni contenidos internos de otras aplicaciones; únicamente monitorea el nombre del paquete en primer plano para cuantificar el tiempo de foco.", "NOTE")
    
    add_heading_1(doc, "2. Requisitos de Instalación en Dispositivos Móviles")
    add_heading_2(doc, "2.1. Requisitos Mínimos de Hardware y Software")
    
    tbl_req = doc.add_table(rows=5, cols=3)
    tbl_req.cell(0, 0).paragraphs[0].add_run("Componente")
    tbl_req.cell(0, 1).paragraphs[0].add_run("Especificación Mínima")
    tbl_req.cell(0, 2).paragraphs[0].add_run("Recomendado")
    
    tbl_req.cell(1, 0).paragraphs[0].add_run("Sistema Operativo")
    tbl_req.cell(1, 1).paragraphs[0].add_run("Android 8.0 (Oreo, API 26)")
    tbl_req.cell(1, 2).paragraphs[0].add_run("Android 11, 12, 13 o 14")
    
    tbl_req.cell(2, 0).paragraphs[0].add_run("Memoria RAM")
    tbl_req.cell(2, 1).paragraphs[0].add_run("2.0 GB de memoria libre")
    tbl_req.cell(2, 2).paragraphs[0].add_run("4.0 GB o superior")
    
    tbl_req.cell(3, 0).paragraphs[0].add_run("Almacenamiento")
    tbl_req.cell(3, 1).paragraphs[0].add_run("75 MB de espacio disponible")
    tbl_req.cell(3, 2).paragraphs[0].add_run("150 MB para caché de misiones")
    
    tbl_req.cell(4, 0).paragraphs[0].add_run("Conectividad")
    tbl_req.cell(4, 1).paragraphs[0].add_run("Conexión 3G / 4G básica")
    tbl_req.cell(4, 2).paragraphs[0].add_run("Conexión Wi-Fi de alta velocidad")
    format_table(tbl_req)
    
    add_heading_2(doc, "2.2. Procedimiento de Instalación Paso a Paso")
    add_p(doc, "1. Ingrese desde el navegador web de su dispositivo móvil al portal oficial: https://infocusmind-production.up.railway.app")
    add_p(doc, "2. Presione el botón destacado 'Descargar APK v1.1.8 Directo' para descargar el instalador oficial InfocusMind_v1.1.8.apk.")
    add_p(doc, "3. Si el sistema operativo Android muestra la advertencia de seguridad respecto a aplicaciones de fuentes externas, seleccione 'Ajustes' y active 'Confiar en esta fuente'.")
    add_p(doc, "4. Abra el archivo descargado y presione 'Instalar'. Una vez concluido el proceso, pulse 'Abrir' para iniciar la configuración de usuario.")
    
    add_heading_1(doc, "3. Configuración de Permisos de Sistema (Android)")
    add_p(doc, "Para garantizar el funcionamiento de la protección anti-distracciones y la medición de enfoque, InfocusMind requiere dos permisos avanzados del sistema operativo:")
    
    add_heading_2(doc, "3.1. Acceso a Datos de Uso (UsageStatsManager)")
    add_p(doc, "Este permiso permite contabilizar cuántos segundos transcurren si el usuario abandona la sesión de estudio para ingresar a una aplicación no permitida.", bold_prefix="Propósito: ")
    add_p(doc, "Pestaña 'Bloqueo' > Presionar 'Activar en Ajustes' > Ubicar InfocusMind en el listado de aplicaciones y habilitar 'Permitir acceso al seguimiento de uso'.", bold_prefix="Instrucciones: ")
    
    add_heading_2(doc, "3.2. Aplicación de Inicio Predeterminada (Modo Launcher)")
    add_p(doc, "Sustituye la pantalla de inicio habitual por la interfaz de estudio de InfocusMind, garantizando que al presionar el botón central (Home) se retorne inmediatamente al escritorio de concentración.", bold_prefix="Propósito: ")
    add_p(doc, "Pestaña 'Bloqueo' > Presionar 'Activar como Launcher' > Elegir InfocusMind en el diálogo del sistema y pulsar 'Siempre'. Para regresar al launcher habitual, simplemente pulse 'Desactivar Launcher'.", bold_prefix="Instrucciones: ")
    
    add_callout(doc, "CONSEJO PRÁCTICO", "Recomendamos activar el Modo Launcher únicamente durante periodos de estudio intenso (ej: 2 a 3 horas antes de exámenes). Podrá retornar a su interfaz habitual en cualquier momento con un solo toque.", "IMPORTANT")
    
    add_heading_1(doc, "4. Guía Operativa de Funcionalidades Principales")
    
    add_heading_2(doc, "4.1. Registro, Autenticación y Recuperación")
    add_bullet(doc, " Ingrese correo electrónico y contraseña (mínimo 6 caracteres). Se genera una sesión cifrada con token JWT.", bold_prefix="Registro Manual:")
    add_bullet(doc, " Autenticación con un solo toque utilizando las credenciales nativas de Google en el dispositivo.", bold_prefix="Google Sign-In:")
    add_bullet(doc, " Si olvida su contraseña, pulse '¿Olvidaste tu contraseña?'. El sistema enviará un código de verificación de 6 dígitos a su correo electrónico institucional o personal para restablecer su acceso en menos de un minuto.", bold_prefix="Recuperación Transaccional:")
    
    add_heading_2(doc, "4.2. Pestaña 'Misiones' y Temporizador Pomodoro")
    add_p(doc, "La pantalla principal presenta el panel de control con el nivel actual del estudiante, la barra de experiencia (XP) y el listado de misiones del día.")
    add_bullet(doc, " Al presionar 'Iniciar' en una misión, se despliega el temporizador de concentración con cuenta regresiva personalizable.", bold_prefix="Sesiones de Enfoque:")
    add_bullet(doc, " Cada vez que concluya una submisión, marque la casilla de verificación correspondiente para acreditar de 15 a 50 XP a su perfil.", bold_prefix="Marcado de Pasos:")
    
    add_heading_2(doc, "4.3. Pestaña 'Ayudante' (Inteligencia Artificial y Zero UI)")
    add_p(doc, "Permite desglosar metas complejas en un plan de acción ejecutable:")
    add_p(doc, "1. Ingrese el título de su examen o proyecto (ej: 'Proyecto de Programación Orientada a Objetos en Java').")
    add_p(doc, "2. Opcionalmente, presione el icono del micrófono y dicte los requerimientos con voz natural.")
    add_p(doc, "3. Presione 'Dividir con IA'. El modelo generativo analizará la meta y devolverá de 3 a 5 micro-pasos calibrados con tiempos recomendados.")
    
    add_heading_2(doc, "4.4. Pestaña 'Mapa' (Ruta de Aprendizaje)")
    add_p(doc, "El mapa transforma la planificación semanal en un camino de nodos interconectados estilo RPG. Cada nodo superado desbloquea el siguiente nivel del árbol de misiones, permitiendo una visualización espacial del progreso alcanzado.")
    
    add_heading_2(doc, "4.5. Pestaña 'Logros' y Racha de Fuego")
    add_p(doc, "Muestra estadísticas consolidadas de horas estudiadas, minutos ahorrados de redes sociales y medallas otorgadas (ej: 'Primer Paso', 'Guerrero del Enfoque', 'Maestro del Pomodoro'). Mantener la racha de fuego requiere completar al menos una sesión de enfoque cada 24 horas.")
    
    add_heading_1(doc, "5. Sistema de Personalización de Temas Visuales")
    add_p(doc, "InfocusMind cuenta con un motor de diseño integral que adapta no solo la paleta cromática, sino también las tipografías corporativas, el radio de curvatura de las tarjetas y las formas geométricas de las casillas de verificación:")
    
    tbl_temas = doc.add_table(rows=5, cols=4)
    tbl_temas.cell(0, 0).paragraphs[0].add_run("Tema")
    tbl_temas.cell(0, 1).paragraphs[0].add_run("Tipografía")
    tbl_temas.cell(0, 2).paragraphs[0].add_run("Estilo de Casilla")
    tbl_temas.cell(0, 3).paragraphs[0].add_run("Ambiente Recomendado")
    
    tbl_temas.cell(1, 0).paragraphs[0].add_run("Juvenil / Cyberpunk")
    tbl_temas.cell(1, 1).paragraphs[0].add_run("Baloo 2 & Press Start 2P")
    tbl_temas.cell(1, 2).paragraphs[0].add_run("Pixel cuadrado (sombra 3D)")
    tbl_temas.cell(1, 3).paragraphs[0].add_run("Gamers y dinamismo diario")
    
    tbl_temas.cell(2, 0).paragraphs[0].add_run("Maduro / Ejecutivo")
    tbl_temas.cell(2, 1).paragraphs[0].add_run("Plus Jakarta Sans")
    tbl_temas.cell(2, 2).paragraphs[0].add_run("Squircle redondeado cian")
    tbl_temas.cell(2, 3).paragraphs[0].add_run("Ambientes corporativos y universidad")
    
    tbl_temas.cell(3, 0).paragraphs[0].add_run("Biblioteca Cálida")
    tbl_temas.cell(3, 1).paragraphs[0].add_run("Outfit")
    tbl_temas.cell(3, 2).paragraphs[0].add_run("Cápsula circular ámbar")
    tbl_temas.cell(3, 3).paragraphs[0].add_run("Lectura nocturna y café")
    
    tbl_temas.cell(4, 0).paragraphs[0].add_run("Monocromo Neutral")
    tbl_temas.cell(4, 1).paragraphs[0].add_run("Inter")
    tbl_temas.cell(4, 2).paragraphs[0].add_run("Cuadrado geométrico B&W")
    tbl_temas.cell(4, 3).paragraphs[0].add_run("Concentración zen sin colores")
    format_table(tbl_temas)
    
    add_heading_1(doc, "6. Facturación y Suscripción InfocusMind Plus (PayPal)")
    add_p(doc, "El plan gratuito otorga 10 fragmentaciones automáticas con IA y 5 mapas activos. Para estudiantes de alta exigencia, la suscripción InfocusMind Plus ofrece capacidad ilimitada:")
    add_bullet(doc, " $3.99 USD / mes (renovación mensual, cancelación flexible).", bold_prefix="Plan Mensual:")
    add_bullet(doc, " $14.99 USD / semestre ($2.49/mes — 38% de ahorro para ciclos académicos).", bold_prefix="Plan Semestral Estudiante:")
    add_p(doc, "El pago se procesa bajo la pasarela oficial cifrada de PayPal Smart Checkout con tarjetas de débito o crédito bancarias, emitiendo de forma instantánea una factura electrónica digital al correo del usuario.")
    
    add_heading_1(doc, "7. Resolución de Problemas Frecuentes (FAQ)")
    
    tbl_faq = doc.add_table(rows=5, cols=3)
    tbl_faq.cell(0, 0).paragraphs[0].add_run("Incidencia")
    tbl_faq.cell(0, 1).paragraphs[0].add_run("Causa Raíz")
    tbl_faq.cell(0, 2).paragraphs[0].add_run("Solución Recomendada")
    
    tbl_faq.cell(1, 0).paragraphs[0].add_run("No se detectan las apps distractoras.")
    tbl_faq.cell(1, 1).paragraphs[0].add_run("Falta el permiso de Acceso a Datos de Uso.")
    tbl_faq.cell(1, 2).paragraphs[0].add_run("Ajustes > Aplicaciones > Acceso especial > Uso > Habilitar InfocusMind.")
    
    tbl_faq.cell(2, 0).paragraphs[0].add_run("El código de recuperación no llega al correo.")
    tbl_faq.cell(2, 1).paragraphs[0].add_run("Correo mal digitado o filtrado en carpeta de Spam.")
    tbl_faq.cell(2, 2).paragraphs[0].add_run("Verifique la carpeta 'No deseados' de Gmail o intente con su correo registrado.")
    
    tbl_faq.cell(3, 0).paragraphs[0].add_run("La sesión Pomodoro se cierra sola en reposo.")
    tbl_faq.cell(3, 1).paragraphs[0].add_run("Optimizador agresivo de batería del fabricante.")
    tbl_faq.cell(3, 2).paragraphs[0].add_run("Ajustes > Batería > InfocusMind > Seleccionar 'Sin restricciones'.")
    
    tbl_faq.cell(4, 0).paragraphs[0].add_run("Deseo dar de baja la suscripción Plus.")
    tbl_faq.cell(4, 1).paragraphs[0].add_run("Gestión de suscripciones en cuenta PayPal.")
    tbl_faq.cell(4, 2).paragraphs[0].add_run("Ingrese a paypal.com > Configuración > Pagos automáticos > Cancelar InfocusMind.")
    format_table(tbl_faq)
    
    doc.save(output_path)
    print(f"Manual de Usuario generado exitosamente en: {output_path}")

# -------------------------------------------------------------
# 2. GENERACIÓN DEL MANUAL TÉCNICO
# -------------------------------------------------------------
def generar_manual_tecnico(output_path):
    doc = docx.Document()
    setup_headers_and_footers(doc, "Manual Técnico y de Arquitectura")
    
    # --- PORTADA FORMAL ---
    p_inst = doc.add_paragraph()
    p_inst.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_inst = p_inst.add_run("UNIVERSIDAD POLITÉCNICA ESTATAL DEL CARCHI\nFACULTAD DE INDUSTRIAS AGROPECUARIAS Y CIENCIAS AMBIENTALES\nCARRERA DE COMPUTACIÓN")
    r_inst.font.name = "Calibri"
    r_inst.font.size = Pt(12)
    r_inst.bold = True
    r_inst.font.color.rgb = RGBColor(70, 70, 70)
    
    doc.add_paragraph().paragraph_format.space_before = Pt(30)
    
    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_title = p_title.add_run("MANUAL TÉCNICO Y DE ARQUITECTURA")
    r_title.font.name = "Calibri"
    r_title.font.size = Pt(24)
    r_title.bold = True
    r_title.font.color.rgb = RGBColor(31, 73, 125)
    
    p_sub = doc.add_paragraph()
    p_sub.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_sub = p_sub.add_run("Especificación de Ingeniería de Software, Backend Cloud y Servicios Nativos Android\nInfocusMind — Versión 1.1.8 (Build 9)")
    r_sub.font.name = "Calibri"
    r_sub.font.size = Pt(13)
    r_sub.font.color.rgb = RGBColor(100, 100, 100)
    
    doc.add_paragraph().paragraph_format.space_before = Pt(100)
    
    p_meta = doc.add_paragraph()
    p_meta.alignment = WD_ALIGN_PARAGRAPH.CENTER
    r_meta = p_meta.add_run("EQUIPO DE DESARROLLO (AUTORES):\n")
    r_meta.bold = True
    r_meta.font.size = Pt(11)
    
    r_auth = p_meta.add_run("Dylan Cuaces • Patrick Riofrio • Benjamin Valencia • Javier Bolaños\n\n")
    r_auth.font.size = Pt(11)
    r_auth.bold = True
    r_auth.font.color.rgb = RGBColor(31, 73, 125)
    
    r_loc = p_meta.add_run("Tulcán, Carchi — Ecuador\nNoviembre 2026")
    r_loc.font.size = Pt(10.5)
    r_loc.font.color.rgb = RGBColor(120, 120, 120)
    
    doc.add_page_break()
    
    # --- CONTROL DEL DOCUMENTO ---
    add_heading_1(doc, "Ficha de Ingeniería y Control del Documento")
    add_p(doc, "El presente manual técnico contiene las especificaciones formales de arquitectura de software, modelo de datos relacional, contratos de interfaz REST y componentes nativos Android que sustentan la plataforma InfocusMind v1.1.8.")
    
    tbl_ctrl = doc.add_table(rows=6, cols=2)
    tbl_ctrl.cell(0, 0).paragraphs[0].add_run("Identificador:")
    tbl_ctrl.cell(0, 1).paragraphs[0].add_run("IFM-ENG-ARCH-2026-v1.1.8")
    tbl_ctrl.cell(1, 0).paragraphs[0].add_run("Autores de Software:")
    tbl_ctrl.cell(1, 1).paragraphs[0].add_run("Dylan Cuaces, Patrick Riofrio, Benjamin Valencia, Javier Bolaños")
    tbl_ctrl.cell(2, 0).paragraphs[0].add_run("Pila Tecnológica Principal:")
    tbl_ctrl.cell(2, 1).paragraphs[0].add_run("Flutter 3.x (Dart), Dart Shelf Server, PostgreSQL, PayPal Live API, Resend API")
    tbl_ctrl.cell(3, 0).paragraphs[0].add_run("Infraestructura Cloud:")
    tbl_ctrl.cell(3, 1).paragraphs[0].add_run("Railway PaaS (Servicio de Backend y Base de Datos Gestionada)")
    tbl_ctrl.cell(4, 0).paragraphs[0].add_run("Repositorio Oficial:")
    tbl_ctrl.cell(4, 1).paragraphs[0].add_run("https://github.com/Mikic137/infocusmind")
    tbl_ctrl.cell(5, 0).paragraphs[0].add_run("Entorno de Producción:")
    tbl_ctrl.cell(5, 1).paragraphs[0].add_run("https://infocusmind-production.up.railway.app")
    format_table(tbl_ctrl)
    
    doc.add_paragraph().paragraph_format.space_after = Pt(10)
    
    # --- ÍNDICE GENERAL ---
    add_heading_1(doc, "Índice de Contenido Técnico")
    toc_items = [
        ("1. Visión General de la Arquitectura de Software", "3"),
        ("2. Pila Tecnológica y Dependencias Homologadas", "4"),
        ("3. Modelo de Datos Relacional y Esquema SQL (PostgreSQL)", "5"),
        ("4. Especificación Formal de Endpoints REST", "7"),
        ("5. Protocolo de Seguridad y Transaccionalidad PayPal Live", "9"),
        ("6. Integración Nativa con el Sistema Operativo Android", "10"),
        ("7. Servicio Transaccional de Correo Electrónico (Resend API)", "11"),
        ("8. Actualizador Dinámico OTA (Over-The-Air)", "12")
    ]
    tbl_toc = doc.add_table(rows=len(toc_items), cols=2)
    tbl_toc.alignment = WD_TABLE_ALIGNMENT.CENTER
    for idx, (section_title, page_num) in enumerate(toc_items):
        tbl_toc.cell(idx, 0).paragraphs[0].add_run(section_title)
        tbl_toc.cell(idx, 1).paragraphs[0].add_run(page_num)
        tbl_toc.cell(idx, 1).paragraphs[0].alignment = WD_ALIGN_PARAGRAPH.RIGHT
    format_table(tbl_toc, header_bg="1F497D", alt_bg="F1F5F9")
    
    doc.add_page_break()
    
    # --- CUERPO DEL MANUAL TÉCNICO ---
    add_heading_1(doc, "1. Visión General de la Arquitectura de Software")
    add_p(doc, "InfocusMind adopta una arquitectura desacoplada basada en micro-servicios y un cliente móvil de alto rendimiento desarrollado sobre Flutter, garantizando una separación estricta entre la capa de presentación, la lógica de dominio y los servicios de infraestructura.")
    
    arch_diagram = """
┌────────────────────────────────────────────────────────┐
│               CLIENTE MÓVIL (FLUTTER 3.X / DART)        │
│  - Presentación: Riverpod (Inyección) + GoRouter       │
│  - Platform Channels: UsageStats & Home Launcher Intent│
│  - Seguridad Local: Android KeyStore (AES-256 GCM)     │
└───────────────────────────┬────────────────────────────┘
                            │ HTTPS / REST (Tokens JWT)
                            ▼
┌────────────────────────────────────────────────────────┐
│               SERVIDOR BACKEND (DART SHELF)            │
│  - Middlewares: Auth Bearer + Version Check (vCode>=9) │
│  - Controladores: Tasks, AI DeepSeek, PayPal, Metrics  │
│  - Servicio Transaccional: Resend Email Client         │
└───────────────────────────┬────────────────────────────┘
                            │ Driver postgres.dart (Pool de Conexiones)
                            ▼
┌────────────────────────────────────────────────────────┐
│            BASE DE DATOS RELACIONAL (POSTGRESQL)       │
│  - Esquema Relacional con Integridad Referencial ACID  │
│  - Tablas: users, profiles, tasks, steps, distractions │
└────────────────────────────────────────────────────────┘
    """
    add_code_block(doc, arch_diagram)
    
    add_heading_1(doc, "2. Pila Tecnológica y Dependencias Homologadas")
    add_heading_2(doc, "2.1. Ecosistema Móvil (Flutter)")
    add_bullet(doc, " Motor gráfico de alto rendimiento compilado AOT nativo para arquitecturas ARM64 y x86_64.", bold_prefix="Flutter SDK 3.13+ / Dart 3.3+: ")
    add_bullet(doc, " Manejador de estado reactivo que evita recomposiciones innecesarias en el árbol de widgets.", bold_prefix="flutter_riverpod (v3.4.3): ")
    add_bullet(doc, " Enrutamiento declarativo con soporte para protección de rutas y deep-linking.", bold_prefix="go_router (v18.1.2): ")
    add_bullet(doc, " Almacenamiento seguro cifrado mediante hardware en Android KeyStore.", bold_prefix="flutter_secure_storage (v9.0.0): ")
    add_bullet(doc, " Cliente HTTP con interceptores automáticos de autenticación JWT.", bold_prefix="dio (v5.11.1): ")
    
    add_heading_2(doc, "2.2. Ecosistema Backend (Dart Shelf)")
    add_bullet(doc, " Servidor HTTP modular con soporte para middlewares de compresión, CORS y enrutamiento dinámico.", bold_prefix="shelf (v1.4.2) & shelf_router (v1.1.4): ")
    add_bullet(doc, " Emisión y verificación de tokens con algoritmo criptográfico HMAC-SHA256.", bold_prefix="dart_jsonwebtoken (v2.14.0): ")
    add_bullet(doc, " Hashing de contraseñas con salado criptográfico de 10 rondas.", bold_prefix="bcrypt (v1.1.3): ")
    add_bullet(doc, " Conexión nativa con pooling asíncrono y consultas parametrizadas contra inyecciones SQL.", bold_prefix="postgres (v3.1.2): ")
    
    add_heading_1(doc, "3. Modelo de Datos Relacional y Esquema SQL (PostgreSQL)")
    add_p(doc, "A continuación se detalla la definición formal del esquema relacional implementado en la base de datos de producción:")
    
    sql_schema = """-- Tabla de Cuentas de Usuario y Credenciales
CREATE TABLE IF NOT EXISTS users (
  id SERIAL PRIMARY KEY,
  email VARCHAR(255) UNIQUE NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  is_premium BOOLEAN NOT NULL DEFAULT false,
  ai_count INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Perfil de Usuario y Metadatos JSONB
CREATE TABLE IF NOT EXISTS profiles (
  user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  data JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Objetivos y Misiones Académicas
CREATE TABLE IF NOT EXISTS tasks (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title VARCHAR(255) NOT NULL,
  details TEXT,
  status VARCHAR(50) DEFAULT 'pending',
  created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);

-- Subtareas Fragmentadas por Inteligencia Artificial
CREATE TABLE IF NOT EXISTS task_steps (
  id SERIAL PRIMARY KEY,
  task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  title VARCHAR(255) NOT NULL,
  est_minutes INTEGER NOT NULL,
  done BOOLEAN NOT NULL DEFAULT false
);

-- Auditoría de Sesiones Pomodoro Realizadas
CREATE TABLE IF NOT EXISTS focus_sessions (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  step_id INTEGER REFERENCES task_steps(id) ON DELETE SET NULL,
  step_title VARCHAR(255),
  est_minutes INTEGER NOT NULL,
  actual_seconds INTEGER NOT NULL,
  status VARCHAR(50) DEFAULT 'completed',
  counts_for_learning BOOLEAN DEFAULT true,
  started_at TIMESTAMPTZ NOT NULL,
  ended_at TIMESTAMPTZ NOT NULL
);

-- Registro de Infracciones y Fugas en Redes Sociales
CREATE TABLE IF NOT EXISTS distraction_logs (
  id SERIAL PRIMARY KEY,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  app_name VARCHAR(100) NOT NULL,
  package_name VARCHAR(255) NOT NULL,
  seconds INTEGER NOT NULL,
  created_at TIMESTAMPTZ DEFAULT CURRENT_TIMESTAMP
);"""
    add_code_block(doc, sql_schema)
    
    add_heading_1(doc, "4. Especificación Formal de Endpoints REST")
    add_p(doc, "Todos los endpoints de la API operan sobre TLS/HTTPS y responden en formato JSON estructurado:")
    
    tbl_api = doc.add_table(rows=8, cols=4)
    tbl_api.cell(0, 0).paragraphs[0].add_run("Método")
    tbl_api.cell(0, 1).paragraphs[0].add_run("Ruta del Endpoint")
    tbl_api.cell(0, 2).paragraphs[0].add_run("Autenticación")
    tbl_api.cell(0, 3).paragraphs[0].add_run("Función")
    
    tbl_api.cell(1, 0).paragraphs[0].add_run("POST")
    tbl_api.cell(1, 1).paragraphs[0].add_run("/auth/login")
    tbl_api.cell(1, 2).paragraphs[0].add_run("Pública")
    tbl_api.cell(1, 3).paragraphs[0].add_run("Autentica credenciales y genera token JWT.")
    
    tbl_api.cell(2, 0).paragraphs[0].add_run("POST")
    tbl_api.cell(2, 1).paragraphs[0].add_run("/auth/register")
    tbl_api.cell(2, 2).paragraphs[0].add_run("Pública")
    tbl_api.cell(2, 3).paragraphs[0].add_run("Crea nueva cuenta de estudiante.")
    
    tbl_api.cell(3, 0).paragraphs[0].add_run("POST")
    tbl_api.cell(3, 1).paragraphs[0].add_run("/auth/recover-request")
    tbl_api.cell(3, 2).paragraphs[0].add_run("Pública")
    tbl_api.cell(3, 3).paragraphs[0].add_run("Despacha código OTP mediante Resend API.")
    
    tbl_api.cell(4, 0).paragraphs[0].add_run("GET")
    tbl_api.cell(4, 1).paragraphs[0].add_run("/tasks")
    tbl_api.cell(4, 2).paragraphs[0].add_run("Bearer Token")
    tbl_api.cell(4, 3).paragraphs[0].add_run("Obtiene listado de misiones del usuario.")
    
    tbl_api.cell(5, 0).paragraphs[0].add_run("POST")
    tbl_api.cell(5, 1).paragraphs[0].add_run("/onboarding/chat")
    tbl_api.cell(5, 2).paragraphs[0].add_run("Bearer Token")
    tbl_api.cell(5, 3).paragraphs[0].add_run("Invoca motor de IA para fragmentación de metas.")
    
    tbl_api.cell(6, 0).paragraphs[0].add_run("POST")
    tbl_api.cell(6, 1).paragraphs[0].add_run("/paypal/capture-success")
    tbl_api.cell(6, 2).paragraphs[0].add_run("Bearer Token")
    tbl_api.cell(6, 3).paragraphs[0].add_run("Verifica orden PayPal y activa InfocusMind Plus.")
    
    tbl_api.cell(7, 0).paragraphs[0].add_run("GET")
    tbl_api.cell(7, 1).paragraphs[0].add_run("/app/version")
    tbl_api.cell(7, 2).paragraphs[0].add_run("Pública")
    tbl_api.cell(7, 3).paragraphs[0].add_run("Valida versiones obsoletas para forzado de parche.")
    format_table(tbl_api)
    
    add_heading_1(doc, "5. Protocolo de Seguridad y Transaccionalidad PayPal Live")
    add_p(doc, "La arquitectura de monetización implementa verificación bilateral Server-to-Server para prevenir cualquier tipo de vulneración o simulación de compras locales:")
    
    flow_p = """
[ App Móvil ]                    [ Servidor Railway ]               [ Servidor PayPal ]
      │                                   │                                  │
      ├─ 1. Solicita URL de pago ────────►│                                  │
      │◄─ 2. Retorna URL firmada ─────────┤                                  │
      │                                   │                                  │
      ├─ 3. Abre PayPal Smart Checkout ───┼─────────────────────────────────►│ (Usuario paga)
      │◄─ 4. Recibe Order ID ─────────────┼──────────────────────────────────┤
      │                                   │                                  │
      ├─ 5. POST /paypal/capture-success ─►│                                  │
      │   (Order ID)                      ├─ 6. Consulta estado oficial ────►│
      │                                   │◄─ 7. Estado: 'COMPLETED' ────────┤
      │                                   │                                  │
      │                                   ├─ 8. UPDATE users is_premium=true │
      │                                   ├─ 9. Envía Factura vía Resend API │
      │◄─ 10. HTTP 200 {is_premium: true}─┤                                  │
    """
    add_code_block(doc, flow_p)
    
    add_heading_1(doc, "6. Integración Nativa con el Sistema Operativo Android")
    add_p(doc, "Para garantizar que el bloqueo sea infranqueable durante las sesiones de estudio, InfocusMind registra un filtro de intención en el AndroidManifest.xml para actuar como pantalla de inicio:")
    
    manifest_code = """<activity
    android:name=".MainActivity"
    android:launchMode="singleTop"
    android:theme="@style/LaunchTheme"
    android:windowSoftInputMode="adjustResize">
    
    <!-- Filtro de Intención para actuar como Home Launcher -->
    <intent-filter>
        <action android:name="android.intent.action.MAIN" />
        <category android:name="android.intent.category.HOME" />
        <category android:name="android.intent.category.DEFAULT" />
    </intent-filter>
</activity>"""
    add_code_block(doc, manifest_code)
    
    add_heading_1(doc, "7. Servicio Transaccional de Correo Electrónico (Resend API)")
    add_p(doc, "El backend integra el servicio de correo transaccional de Resend para despachar automáticamente los códigos OTP de recuperación de contraseña y las facturas electrónicas de compra:")
    add_bullet(doc, " Envío inmediato con código numérico de 6 dígitos con expiración de 15 minutos en memoria.", bold_prefix="Recuperación de Contraseña:")
    add_bullet(doc, " Generación y despacho automático de confirmación de pago oficial con desglose de impuestos y número de orden de PayPal.", bold_prefix="Factura Digital Plus:")
    
    add_heading_1(doc, "8. Actualizador Dinámico OTA (Over-The-Air)")
    add_p(doc, "El endpoint /app/version y /app/data-sync implementa una política estricta de control de versión. Cuando se detecta que el cliente móvil ejecuta un versionCode inferior al mínimo requerido (actualmente 9 para la v1.1.8), el sistema despliega automáticamente la interfaz interactiva de parcheo bloqueando llamadas obsoletas al backend hasta que el usuario actualice la aplicación.")
    
    doc.save(output_path)
    print(f"Manual Técnico generado exitosamente en: {output_path}")

if __name__ == "__main__":
    docs_dir = r"C:\Users\dylan\Documents\infocusmind\docs"
    usr_doc = os.path.join(docs_dir, "Manual_de_Usuario_InfocusMind_v1.1.8.docx")
    tech_doc = os.path.join(docs_dir, "Manual_Tecnico_InfocusMind_v1.1.8.docx")
    
    generar_manual_usuario(usr_doc)
    generar_manual_tecnico(tech_doc)
    print("Ambos manuales generados con éxito bajo estándares IEEE 1063 y ISO/IEC 26514.")
