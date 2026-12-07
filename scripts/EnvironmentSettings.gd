@tool
class_name EnvironmentSettings
extends WorldEnvironment

func set_theme(settings: RoomSettings):
	environment.background_color = settings.background_color
	environment.ambient_light_color = settings.ambient_light_color
	environment.volumetric_fog_enabled = settings.volumetric_fog
	environment.volumetric_fog_density = settings.volumetric_fog_density
