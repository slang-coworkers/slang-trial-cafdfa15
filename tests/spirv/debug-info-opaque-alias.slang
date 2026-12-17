//TEST:SIMPLE(filecheck=CHECK_O0):-target spirv -entry main -stage compute -g2 -O0 -emit-spirv-directly
//TEST:SIMPLE(filecheck=CHECK_OPT):-target spirv -entry main -stage compute -g2 -O1 -emit-spirv-directly

// Test that function-local aliases of opaque resource values (textures and
// samplers) receive source-level debug variables: a DebugLocalVariable plus a
// DebugValue associating the loaded opaque handle with the alias. Opaque
// handle values have no storage representation, so unlike the scalar control
// they must not get a backing function-scope OpVariable/DebugDeclare.

[[vk::binding(0)]]
Texture2D<float4> inputTexture;

[[vk::binding(1)]]
SamplerState inputSampler;

[[vk::binding(2)]]
RWStructuredBuffer<float4> results;

[shader("compute")]
[numthreads(1, 1, 1)]
void main(uint3 tid : SV_DispatchThreadID)
{
    int scalarMarker = 5;
    Texture2D<float4> textureAlias = inputTexture;
    SamplerState samplerAlias = inputSampler;

    float2 uv = (float2(tid.xy) + 0.5) / 64.0;
    float4 sampledValue = textureAlias.SampleLevel(samplerAlias, uv, 0.0);
    results[tid.x] =
        sampledValue + float4(float(scalarMarker) * 0.001, 0.0, 0.0, 0.0);
}

// The aliases must receive named DebugLocalVariable records, and must not get
// backing function-scope OpVariables (unlike the scalar control at -O0).
// CHECK_O0: OpEntryPoint
// CHECK_O0-NOT: _dbgvar_textureAlias
// CHECK_O0-NOT: _dbgvar_samplerAlias
// CHECK_O0-DAG: [[TEX_NAME:%[0-9]+]] = OpString "textureAlias"
// CHECK_O0-DAG: [[TEX_LV:%[A-Za-z_0-9]+]] = OpExtInst %void {{.*}} DebugLocalVariable [[TEX_NAME]]
// CHECK_O0-DAG: [[SMP_NAME:%[0-9]+]] = OpString "samplerAlias"
// CHECK_O0-DAG: [[SMP_LV:%[A-Za-z_0-9]+]] = OpExtInst %void {{.*}} DebugLocalVariable [[SMP_NAME]]
// CHECK_O0-DAG: [[SCALAR_STR:%[0-9]+]] = OpString "scalarMarker"
// CHECK_O0-DAG: [[SCALAR_LV:%[A-Za-z_0-9]+]] = OpExtInst %void {{.*}} DebugLocalVariable [[SCALAR_STR]]

// The scalar control keeps its backing variable and DebugDeclare at -O0.
// CHECK_O0: %{{[0-9]+}} = OpExtInst %void {{.*}} DebugDeclare [[SCALAR_LV]]

// The alias DebugValues must reference the loaded opaque handles, not the
// descriptor pointers of the global resources.
// CHECK_O0: [[TEX_LOAD:%[0-9]+]] = OpLoad {{.*}} %inputTexture
// CHECK_O0: %{{[0-9]+}} = OpExtInst %void {{.*}} DebugValue [[TEX_LV]] [[TEX_LOAD]]
// CHECK_O0: [[SMP_LOAD:%[0-9]+]] = OpLoad {{.*}} %inputSampler
// CHECK_O0: %{{[0-9]+}} = OpExtInst %void {{.*}} DebugValue [[SMP_LV]] [[SMP_LOAD]]

// The aliases must not get any backing function-scope OpVariable.
// CHECK_O0-NOT: _dbgvar_textureAlias
// CHECK_O0-NOT: _dbgvar_samplerAlias
// CHECK_O0: OpFunctionEnd

// At -O1 the scalar control's DebugValue is not backed either; the aliases
// must still receive their DebugLocalVariable and DebugValue records.
// CHECK_OPT-NOT: _dbgvar_textureAlias
// CHECK_OPT-NOT: _dbgvar_samplerAlias
// CHECK_OPT-DAG: [[TEX_NAME:%[0-9]+]] = OpString "textureAlias"
// CHECK_OPT-DAG: [[TEX_LV:%[A-Za-z_0-9]+]] = OpExtInst %void {{.*}} DebugLocalVariable [[TEX_NAME]]
// CHECK_OPT-DAG: [[SMP_NAME:%[0-9]+]] = OpString "samplerAlias"
// CHECK_OPT-DAG: [[SMP_LV:%[A-Za-z_0-9]+]] = OpExtInst %void {{.*}} DebugLocalVariable [[SMP_NAME]]
// CHECK_OPT: %{{[0-9]+}} = OpExtInst %void {{.*}} DebugValue [[TEX_LV]] %{{[0-9]+}}
// CHECK_OPT: %{{[0-9]+}} = OpExtInst %void {{.*}} DebugValue [[SMP_LV]] %{{[0-9]+}}
// CHECK_OPT: OpFunctionEnd
