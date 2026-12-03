-- Alinea la validación de reservas con la duración de 30 minutos del sitio.
-- La promoción Amigos reserva tres cortes consecutivos de 30 minutos (90 total).

CREATE OR REPLACE FUNCTION public.crear_turno(
    p_nombre text,
    p_telefono text,
    p_servicio text,
    p_precio bigint,
    p_fecha date,
    p_horario time without time zone,
    p_duracion bigint,
    p_promocion text DEFAULT NULL::text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
    v_precio bigint;
    v_duracion bigint := 30;
    v_duracion_bloque bigint := 30;
BEGIN
    IF p_promocion = 'lunes' THEN
        IF extract(isodow FROM p_fecha) <> 1 THEN
            RETURN false;
        END IF;

        v_precio := 11000;

    ELSIF p_promocion = 'amigos' THEN
        v_precio := 12000;
        v_duracion_bloque := 90;

    ELSIF p_promocion = 'futsal' THEN
        v_precio := 13000;

    ELSE
        CASE p_servicio
            WHEN 'Corte de pelo' THEN
                v_precio := 14000;
            WHEN 'Corte + Barba' THEN
                v_precio := 16000;
            WHEN 'Color / Claritos' THEN
                v_precio := 50000;
            ELSE
                RETURN false;
        END CASE;
    END IF;

    LOCK TABLE public.turnos IN SHARE ROW EXCLUSIVE MODE;

    IF EXISTS (
        SELECT 1
        FROM public.turnos t
        WHERE t.fecha = p_fecha
          AND t.estado = 'confirmado'
          AND p_horario < (t.horario + (t.duracion * interval '1 minute'))
          AND (p_horario + (v_duracion_bloque * interval '1 minute')) > t.horario
    ) THEN
        RETURN false;
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.horarios_bloqueados hb
        WHERE hb.fecha = p_fecha
          AND p_horario < hb.hora_fin
          AND (p_horario + (v_duracion_bloque * interval '1 minute')) > hb.hora_inicio
    ) THEN
        RETURN false;
    END IF;

    IF p_promocion = 'amigos' THEN
        INSERT INTO public.turnos (
            nombre, telefono, servicio, precio, fecha, horario, duracion, estado, promocion
        )
        VALUES
            (p_nombre || ' - Amigo 1', p_telefono, 'Corte de pelo', 12000,
             p_fecha, p_horario, 30, 'confirmado', 'amigos'),
            (p_nombre || ' - Amigo 2', p_telefono, 'Corte de pelo', 12000,
             p_fecha, p_horario + interval '30 minutes', 30, 'confirmado', 'amigos'),
            (p_nombre || ' - Amigo 3', p_telefono, 'Corte de pelo', 12000,
             p_fecha, p_horario + interval '60 minutes', 30, 'confirmado', 'amigos');
    ELSE
        INSERT INTO public.turnos (
            nombre, telefono, servicio, precio, fecha, horario, duracion, estado, promocion
        )
        VALUES (
            p_nombre, p_telefono, p_servicio, v_precio, p_fecha,
            p_horario, v_duracion, 'confirmado', p_promocion
        );
    END IF;

    RETURN true;
END;
$function$;
