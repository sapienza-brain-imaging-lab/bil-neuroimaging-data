classdef DataSpace < double
	enumeration
		Unknown   (0)
		Scanner   (1)
		Native    (1)
		
		T1w	      (2)
		Aligned   (2)
		Subject   (2)
		
		Talairach (3)
		
		MNI152Lin				(5)
		MNI152NLin2009aSym		(6)
		MNI152NLin2009aAsym		(7)
		MNI152NLin2009bSym		(8)
		MNI152NLin2009bAsym		(9)
		MNI152NLin2009cSym		(10)
		MNI152NLin2009cAsym		(11)
		MNI152NLin6Sym			(12)
		MNI152NLin6Asym			(4)
		Mni152					(4)
		
		MNI305					(14)
		ICBM452AirSpace			(15)
		ICBM452Warp5Space		(16)
		IXI549Space				(17)
		NIHPD					(18)
		OASIS30AntsOASISAnts	(19)
		OASIS30Atropos			(20)
		UNCInfant				(21)
		
		fsaverage				(101)
		fsaverageSym			(102)
		fsLR					(103)
	end

	methods (Static)
		function space = get (str)
			if ~nargin || isempty(str)
				space = ni.types.DataSpace.Unknown;
			elseif ischar(str) || iscellstr(str) || isstring(str)
				space = ni.types.DataSpace(str);
			elseif isa(str, 'ni.types.DataSpace')
				space = str;
			else
				warning('Invalid data space specification.');
				space = ni.types.DataSpace.Unknown;
			end
		end
	end

	methods
		function flag = hasSurfaces (this)
			flag = this >= ni.types.DataSpace.fsaverage;
		end
	end
end
