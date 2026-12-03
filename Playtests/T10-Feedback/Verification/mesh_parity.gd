extends SceneTree
func _initialize():
 var fit=load("res://field_conveyor_fittings.gd").new()
 fit.install()
 var failures=0
 for family in fit.library:
  var actual:ArrayMesh=fit.library[family][1]
  var saved:ArrayMesh=load("/tmp/t10-purchase-hitch/fitted/"+family+".res")
  if saved.get_surface_count()!=actual.get_surface_count():failures+=1
  for i in actual.get_surface_count():
   var orig:ShaderMaterial=actual.surface_get_material(i)
   var new_mat:ShaderMaterial=saved.surface_get_material(i)
   if orig.shader.resource_path!=new_mat.shader.resource_path:failures+=1
   if var_to_bytes(actual.surface_get_arrays(i))!=var_to_bytes(saved.surface_get_arrays(i)):failures+=1
   for uniform in orig.shader.get_shader_uniform_list():
    var a=orig.get_shader_parameter(uniform.name)
    var b=new_mat.get_shader_parameter(uniform.name)
    if a is Resource:
     if not b is Resource or a.resource_path!=b.resource_path:failures+=1
    elif a!=b:failures+=1
  print("FAMILY ",family," surfaces=",actual.get_surface_count()," accumulated_failures=",failures)
 fit.free()
 quit(failures)
