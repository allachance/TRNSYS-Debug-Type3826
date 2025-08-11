Subroutine Type3826
   !------------------------------------------------------------------------------------
   !    DESCRIPTION
   !------------------------------------------------------------------------------------
   ! Subroutine Type3826  is a TRNSYS debugging component that monitors input signals
   ! and raises either a WARNING or an ERROR when specified conditions are met.
   ! Each input is evaluated against a trigger value according to the selected
   ! trigger mode, and the component responds based on the configured flag mode.
   !
   ! Parameters:
   !   Flag Mode - Defines the type of message generated when the condition is met:
   !       Mode 1: Raise a WARNING
   !       Mode 2: Raise an ERROR
   !
   !   Trigger Mode - Defines how each input is compared to the trigger value:
   !       Mode 1: Flag when an input is equal to the trigger value.
   !       Mode 2: Flag when an input is greater than the trigger value.
   !       Mode 3: Flag when an input is smaller than the trigger value.
   !
   !   Trigger Value - The numerical value used as the comparison reference.
   !
   ! Inputs:
   !   Dynamic Number of Inputs – Each input signal is checked against the
   !   trigger value according to the selected trigger mode.
   !
   ! Version History:
   !   2025-08-01 – A. Lachance: Original implementation.
   !
   ! Export this subroutine for use in external DLLs.
   !DEC$ATTRIBUTES DLLEXPORT :: TYPE3826
   !------------------------------------------------------------------------------------
   !    VARIABLES
   !------------------------------------------------------------------------------------
   Use TrnsysConstants
   Use TrnsysFunctions
   Implicit None

   Double Precision :: timestep, time
   Integer :: currentUnit, currentType

   Integer :: flag_mode, trigger_mode, input_count, input_index
   Double Precision :: trigger_value, input_value
   logical :: flag_status

   !------------------------------------------------------------------------------------
   !    INITIALIZATION
   !------------------------------------------------------------------------------------
   ! Get global TRNSYS simulation variables
   time = getSimulationTime()
   timestep = getSimulationTimeStep()
   currentUnit = getCurrentUnit()
   currentType = getCurrentType()

   !------------------------------------------------------------------------------------
   !    VERSION CHECK
   !------------------------------------------------------------------------------------
   If (getIsVersionSigningTime()) Then
      Call SetTypeVersion(17)
      Return
   End If

   !------------------------------------------------------------------------------------
   !    FINAL CALL HANDLING
   !------------------------------------------------------------------------------------
   If (getIsLastCallofSimulation() .or. getIsEndOfTimestep()) Then

      flag_mode = getParameterValue(1)
      trigger_mode = getParameterValue(2)
      trigger_value = getParameterValue(3)
      input_count = getNumberOfInputs()

      flag_status = .FALSE.

      Do input_index = 1, input_count
         input_value = GetInputValue(input_index)

         Select Case (trigger_mode)
         case (1)  ! Equal to trigger value
            if (input_value == trigger_value) flag_status = .true.
         case (2)  ! Greater than trigger value
            if (input_value > trigger_value) flag_status = .true.
         case (3)  ! Less than trigger value
            if (input_value < trigger_value) flag_status = .true.
         end select

         if (flag_status) then
            if (flag_mode == 1) then
               call FoundBadInput(input_index, 'Warning', 'Debug flag triggered')
            else if (flag_mode == 2) then
               call FoundBadInput(input_index, 'Fatal', 'Debug flag triggered')
            End if
         End if
      End do

      If (ErrorFound()) Return

      Return
   End If

   !------------------------------------------------------------------------------------
   !    TYPE INITIALIZATION
   !------------------------------------------------------------------------------------
   If (getIsFirstCallofSimulation()) Then
      input_count = getNumberOfInputs()

      ! TRNSYS Engine Type Calls
      Call SetNumberofParameters(3)
      Call SetNumberofInputs(input_count)
      Call SetNumberofDerivatives(0)
      Call SetNumberofOutputs(0)
      Call SetIterationMode(3)
      Call SetNumberStoredVariables(0, 0)
      Call SetNumberofDiscreteControls(0)

      ! TRNSYS Input and Output Units
      ! Nothing

      Return
   End If

   !------------------------------------------------------------------------------------
   !    INITIAL VALUE SETTING
   !------------------------------------------------------------------------------------
   If (getIsStartTime()) Then
      Return
   End If

   !------------------------------------------------------------------------------------
   !    RE-READ PARAMETERS
   !------------------------------------------------------------------------------------
   If (getIsReReadParameters()) Then
      flag_mode = getParameterValue(1)
      trigger_mode = getParameterValue(2)
      trigger_value = getParameterValue(3)
   End If

   !------------------------------------------------------------------------------------
   !    MAIN TYPE CODE
   !------------------------------------------------------------------------------------

   Return
End
